"""DCM plot inputs from cells 7–9 of alternet_tutorial.ipynb."""

import os
import os.path as op

import pandas as pd
from alternet.annotation import map_tf_ids
import alternet.annotation as annotation
import alternet.postprocessing as postprocessing
from alternet.data_preprocessing import standardize_dataframe
from alternet.dcm_paths import parse_dcm_paths


# Cell 7: use the same local inputs as AlterNetCode/run_dcm.py.
project_dir = op.dirname(op.dirname(op.abspath(__file__)))
data_path = op.join(project_dir, "AlterNetCode", "data")
special_files = op.join(project_dir, "files", "special_files")
appris_path = op.join(special_files, "appris_data.appris.txt")
digger_path = op.join(data_path, "digger_data.csv")
biomart_path = op.join(special_files, "biomart_ensembl116.txt")
tf_list_path = op.join(data_path, "allTFs_hg38.txt")


def read_as_aware_background(path, threshold, chunksize=500_000):
    """Keep the original row order and indices while filtering the large network."""
    with pd.read_csv(path, index_col=0, chunksize=chunksize) as chunks:
        return pd.concat(chunk[chunk.median_importance > threshold] for chunk in chunks)


def main():
    magnet_path, results_path = parse_dcm_paths(project_dir)
    os.makedirs(results_path, exist_ok=True)

    appris_df = pd.read_csv(appris_path, sep='\t')
    biomart = pd.read_csv(biomart_path, sep='\t')
    tf_list = pd.read_csv(tf_list_path, sep='\t', header = None)
    tf_list = map_tf_ids(tf_list, biomart)
    digger = pd.read_csv(digger_path, low_memory=False)
    tf_database = annotation.create_transcipt_annotation_database(tf_list=tf_list, appris_df=appris_df, digger=digger)
    transcript_mapper = annotation.create_transcript_mapping(biomart)

    # Cell 8
    tf_database.to_csv(f"{results_path}/transcript_mapper.tsv", sep='\t')

    # Cell 9
    condi = 'DCM'
    for condi in ['DCM']:


        transcript_data_cp = pd.read_csv(magnet_path, sep='\t')
        gene_data_cp = transcript_data_cp.groupby('gene_id').sum()
        gene_data_cp = gene_data_cp.drop(columns={'transcript_id'})

        gene_data_cp.index.name = 'gene_id'
        gene_data_cp = gene_data_cp.reset_index()

        gene_target_names = list(tf_list['Gene stable ID'].unique())


        gene_data_cp = gene_data_cp.set_index('gene_id')
        gene_data_cp = gene_data_cp.T

        # scale data!!
        gene_data_cp_scaled = standardize_dataframe(gene_data_cp)

        transcript_data_cp = transcript_data_cp.set_index('transcript_id')
        transcript_data_cp = transcript_data_cp.drop('gene_id', axis=1)
        transcript_data_cp = transcript_data_cp.T

        # scale data!!
        transcript_data_cp_scaled = standardize_dataframe(transcript_data_cp)

        # compute isoform categories
        isoform_categories = postprocessing.isoform_categorization(transcript_data_cp, gene_data_cp, tf_list)

        isoform_categories.to_csv(op.join(results_path, f'{condi}_isoform_categories.tsv'), sep='\t')


        iso = pd.read_csv(f"{results_path}/{condi}_unique_isoforms.tsv", index_col=0)
        as_aware_grn_filtered = read_as_aware_background(
            f"{results_path}/{condi}_as_aware.tsv", iso.median_importance.min()
        )
        as_aware_grn_filtered = annotation.annotate_isoform_exclusive_edges(as_aware_grn_filtered, tf_database, transcript_column='source')
        as_aware_grn_filtered.to_csv(f"{results_path}/{condi}_as_aware_annotated.tsv")


if __name__ == "__main__":
    main()
