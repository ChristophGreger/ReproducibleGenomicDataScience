"""Keep the DCM expression matrix and its matching network directory together."""

import argparse
from pathlib import Path


def parse_dcm_paths(project_dir):
    parser = argparse.ArgumentParser()
    parser.add_argument("--dcm70", action="store_true",
                        help="Use the 70%% expression filter and DCM_70 results (default: 90%% and DCM)")
    dcm70 = parser.parse_args().dcm70
    root = Path(project_dir)
    matrix_dir = root / "files/matrix" / ("filtered_70" if dcm70 else "filtered")
    results_dir = root / "AlterNetCode/results" / ("DCM_70" if dcm70 else "DCM")
    return matrix_dir / "transcript_tpm_filtered.tsv", results_dir
