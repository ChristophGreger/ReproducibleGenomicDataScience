"""Rebuild DCM edge tables from saved networks without running inference."""

from collections import Counter, defaultdict
from pathlib import Path
from tempfile import TemporaryDirectory
from time import monotonic

import numpy as np
import pandas as pd
import yaml

from alternet import annotation, postprocessing as pp
from alternet.dcm_paths import parse_dcm_paths
from alternet.runners.run_alternet import add_gene_names_and_save, write_dict_to_yaml
from run_dcm import (
    APPRIS_PATH, BIOMART_PATH, DIGGER_PATH, PREFIX, PROJECT_DIR, RUNS, TF_LIST_PATH,
)


NETWORK_COLUMNS = ["source", "target", "frequency", "mean_importance", "median_importance"]


def partition_network(path, directory, parts=32, chunksize=500_000):
    """Keep every source gene–target pair, including all its isoforms, in one part."""
    count = 0
    print(f"Partitioning {path.name} by target gene")
    # AlterNet writes comma-separated data with a pandas index despite the .tsv suffix.
    with path.open("rb") as f:
        if not path.stat().st_size:
            raise ValueError(f"Empty network in {path}")
        f.seek(-1, 2)
        if f.read() != b"\n":
            raise ValueError(f"Last row of {path} may be incomplete")
    with pd.read_csv(path, index_col=0, float_precision="round_trip", chunksize=chunksize) as chunks:
        for chunk in chunks:
            if (list(chunk.columns) != NETWORK_COLUMNS or chunk.isna().any().any()
                    or not chunk.index.equals(pd.RangeIndex(count, count + len(chunk)))
                    or not pd.api.types.is_integer_dtype(chunk.frequency)
                    or not chunk.frequency.between(1, RUNS).all()):
                raise ValueError(f"Invalid network in {path} after {count:,} rows")
            chunk["part"] = pd.util.hash_pandas_object(chunk.target, index=False) % parts
            chunk.to_parquet(directory, engine="pyarrow", partition_cols=["part"], index=False)
            count += len(chunk)
            if count % 5_000_000 == 0:
                print(f"  {count:,} rows")
    if not count:
        raise ValueError(f"Empty network in {path}")
    return count


def read_part(path):
    if path.exists():
        return pd.read_parquet(path)
    # A target can occur in just one network. Its edges are still candidates.
    return pd.DataFrame(columns=NETWORK_COLUMNS).astype({
        "source": "str", "target": "str", "frequency": "int64",
        "mean_importance": "float64", "median_importance": "float64",
    })


def classify(canonical, aware, mapper, isoforms, genes, counts):
    """Use AlterNet's filters up to the point where a global cutoff is needed."""
    def record(name, result):
        *tables, stats = result
        counts.setdefault(name, Counter()).update(stats)
        return tables[0] if len(tables) == 1 else tables

    canonical = pp.create_edge_key(canonical, source_column="source").rename(
        columns={"source": "source_gene"})
    aware = pp.create_edge_key(pp.map_transcript_to_gene(aware, mapper))
    common = pp.get_common_edges(canonical, aware)
    gene, iso = pp.get_diff(canonical, aware)
    del canonical, aware
    counts["gene_unique_base"] += len(gene)
    counts["isoform_unique_base"] += len(iso)
    gene = record("gene_unique_filter_frequency", pp.frequency_filter(gene, RUNS))
    iso = record("isoform_unique_filter_frequency", pp.frequency_filter(iso, RUNS))
    gene = record("gene_unique_plausibility_filter", pp.plausibility_filtering_gene_unique(gene, genes))
    iso = record("isoform_unique_plausibility_filter", pp.plausibility_filtering(iso, isoforms))

    merged = pp.create_common_edge_dataframe(common)
    del common
    counts["common_base"] += len(merged)
    consistent, other = pp.split_by_isoform_category(merged, genes)
    del merged
    consistent = record("common_consistent_frequency_filter",
                        pp.frequency_filtering_common_edges_dominant(consistent, RUNS))
    consistent = record("common_consitent_dominant_filter",
                        pp.plausibility_filtering_common_edges_dominant(consistent))
    likely_iso, other = record("common_isoform_likely_filter", pp.find_likely_isoform_specific(other))
    likely_gene, other = record("common_gene_likely_filter", pp.find_likely_gene_specific(other))
    other = record("common_ambigous_frequency_filter",
                   pp.frequency_filtering_common_edges_dominant(other, RUNS))
    return {
        "unique_isoforms": iso, "unique_genes": gene, "consistent_both": consistent,
        "likely_isoform_specific": likely_iso, "likely_gene_specific": likely_gene,
        "ambigous": other,
    }


def classify_networks(results, mapper, isoforms, genes, counts):
    survivors = defaultdict(list)
    with TemporaryDirectory(prefix="dcm-post-") as tmp:
        canonical = Path(tmp) / "canonical"
        aware = Path(tmp) / "as_aware"
        for folder in (canonical, aware):
            network = results / f"{PREFIX}_{folder.name}.tsv"
            counts[f"{folder.name}_base"] = partition_network(network, folder)
        parts = sorted({p.name for p in Path(tmp).glob("*/part=*")})
        seen = Counter()
        for i, part in enumerate(parts, 1):
            print(f"Filtering target genes, part {i}/{len(parts)}")
            gene_part, tx_part = read_part(canonical / part), read_part(aware / part)
            seen["canonical_base"] += len(gene_part)
            seen["as_aware_base"] += len(tx_part)
            tables = classify(gene_part, tx_part, mapper, isoforms, genes, counts)
            del gene_part, tx_part
            for name, frame in tables.items():
                survivors[name].append(frame)
        if any(seen[key] != counts[key] for key in ("canonical_base", "as_aware_base")):
            raise ValueError("Partition row counts differ from the input networks")
    return {name: pd.concat(frames, ignore_index=True) for name, frames in survivors.items()}


# Output name, column contributing to the percentile, column actually filtered,
# and tracker key. Keep the two asymmetric choices and key spellings in run_alternet.py.
FILTERS = [
    ("unique_isoforms", "mean_importance", "median_importance", "isoform_unique"),
    ("unique_genes", "median_importance", "median_importance", "gene_unique"),
    ("likely_gene_specific", "median_importance_ge", "median_importance_ge", "likely_gene_specific"),
    ("likely_isoform_specific", "median_importance_te", "median_importance_ge", "likely_isofrom_specific"),
    ("consistent_both", "median_importance_te", "median_importance_te", "common_consistent"),
    ("ambigous", "median_importance_te", "median_importance_te", "common_ambigous"),
]


def filter_importances(tables, counts):
    values = np.concatenate([tables[name][column] for name, column, _, _ in FILTERS])
    cutoff = np.percentile(values, q=80)
    print(f"Global 80th percentile: {cutoff:.16g}")
    for name, _, column, key in FILTERS:
        tables[name], counts[f"{key}_importance_threshold"] = pp.filter_importance(
            tables[name], absolute_treshold=cutoff, importance_column=column)
        print(f"  {name}: {len(tables[name]):,} edges")


def save_tables(tables, biomart, tf_list, gene_mapping, output):
    # These are left joins on one annotation per transcript or gene. Do them once
    # after filtering to avoid carrying annotations through millions of rows.
    print("Reading APPRIS and DIGGER")
    database = annotation.create_transcipt_annotation_database(
        tf_list, pd.read_csv(APPRIS_PATH, sep="\t", low_memory=False),
        pd.read_csv(DIGGER_PATH, low_memory=False))
    # Restore the original importance rankings after concatenating the parts.
    ranking = {
        "unique_isoforms": "median_importance", "unique_genes": "median_importance",
        "consistent_both": "mean_importance_te_ge", "likely_isoform_specific": "median_importance_te",
    }
    for name, table in tables.items():
        print(f"Writing {name}")
        if name in ranking:
            table = table.sort_values(ranking[name], ascending=False, ignore_index=True)
        else:
            table = table.sort_values(["source_transcript", "target_gene"], ignore_index=True)
        if name in ("unique_isoforms", "likely_isoform_specific"):
            table = annotation.annotate_isoform_exclusive_edges(table, database)
        elif name in ("unique_genes", "likely_gene_specific"):
            table = annotation.annotate_gene_exclusive_edges(table, database, gene_mapping)
        elif name == "consistent_both":
            table = annotation.annotate_consistent_edges(table, database)
        add_gene_names_and_save(table, PREFIX, name, output, biomart)


def resume(matrix, results):
    start = monotonic()
    with (results / f"{PREFIX}_runtime.yaml").open() as f:
        runtime = yaml.safe_load(f)
    for network in ("canonical", "as_aware"):
        seconds = runtime.get(network) if isinstance(runtime, dict) else None
        if not isinstance(seconds, (float, int)) or not np.isfinite(seconds) or seconds <= 0:
            raise ValueError(f"Missing {network} runtime. Check that inference finished.")
        if not (results / f"{PREFIX}_{network}.tsv").is_file():
            raise FileNotFoundError(f"Missing {network} network in {results}")

    print(f"Resuming postprocessing from {results}. Inference will be skipped.")
    biomart = pd.read_csv(BIOMART_PATH, sep="\t")
    tf_list = annotation.map_tf_ids(pd.read_csv(TF_LIST_PATH, sep="\t", header=None), biomart)
    data = pd.read_csv(matrix, sep="\t")
    gene_data = data.drop(columns="transcript_id").groupby("gene_id").sum().T
    tx_data = data.set_index("transcript_id").drop(columns="gene_id").T
    isoforms = pp.isoform_categorization(tx_data, gene_data, tf_list)
    genes = pp.get_gene_cases(isoforms)
    gene_mapping = annotation.create_filtered_gene_to_transcripts_mapping(
        biomart, gene_data.columns, tx_data.columns)
    del data, gene_data, tx_data

    counts = Counter()
    tables = classify_networks(results, annotation.create_transcript_mapping(biomart),
                               isoforms, genes, counts)
    filter_importances(tables, counts)
    # Publish only finished tables. Never write the two networks or their runtime.
    with TemporaryDirectory(dir=results, prefix=".post-") as tmp:
        output = Path(tmp)
        save_tables(tables, biomart, tf_list, gene_mapping, output)
        tracker = {k: dict(v) if isinstance(v, Counter) else v for k, v in counts.items()}
        write_dict_to_yaml(tracker, output / f"{PREFIX}_filtering_tracker.yaml")
        for path in output.iterdir():
            path.replace(results / path.name)
    write_dict_to_yaml({"postprocessing_elapsed": monotonic() - start},
                       results / f"{PREFIX}_runtime_postprocessing.yaml")


if __name__ == "__main__":
    resume(*parse_dcm_paths(PROJECT_DIR))
