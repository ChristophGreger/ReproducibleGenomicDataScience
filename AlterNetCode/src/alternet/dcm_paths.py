"""Keep the DCM expression matrix and its matching network directory together."""

import argparse
from pathlib import Path


def parse_dcm_paths(project_dir):
    parser = argparse.ArgumentParser()
    filters = parser.add_mutually_exclusive_group()
    for cutoff in (50, 70):
        filters.add_argument(f"--dcm{cutoff}", dest="cutoff", action="store_const", const=cutoff,
                             help=f"Use the {cutoff}%% matrix and DCM_{cutoff} results (default: 90%% and DCM)")
    cutoff = parser.parse_args().cutoff
    suffix = f"_{cutoff}" if cutoff else ""
    root = Path(project_dir)
    matrix_dir = root / "files/matrix" / f"filtered{suffix}"
    results_dir = root / "AlterNetCode/results" / f"DCM{suffix}"
    return matrix_dir / "transcript_tpm_filtered.tsv", results_dir
