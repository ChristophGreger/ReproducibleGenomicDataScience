#!/usr/bin/env python3
"""Run AlterNet on the filtered 166-sample DCM data.

From the AlterNetCode directory, run:
    pixi run python run_dcm.py

Results are written to AlterNetCode/results/DCM/ with the prefix DCM.
Use --dcm50 or --dcm70 for the corresponding matrix and results/DCM_50/ or results/DCM_70/.
The pipeline standardizes the TPM matrices before network inference.
"""

from pathlib import Path

import pandas as pd

from alternet.dcm_paths import parse_dcm_paths


ALTERNET_DIR = Path(__file__).resolve().parent
PROJECT_DIR = ALTERNET_DIR.parent

BIOMART_PATH = PROJECT_DIR / "files/special_files/biomart_ensembl116.txt"
APPRIS_PATH = PROJECT_DIR / "files/special_files/appris_data.appris.txt"
DIGGER_PATH = ALTERNET_DIR / "data/digger_data.csv"
TF_LIST_PATH = ALTERNET_DIR / "data/allTFs_hg38.txt"

PREFIX = "DCM"
RUNS = 10


def main():
    matrix_path, results_path = parse_dcm_paths(PROJECT_DIR)
    from alternet.runners.run_alternet import alternet_pipeline

    transcript_data = pd.read_csv(matrix_path, sep="\t")
    biomart = pd.read_csv(BIOMART_PATH, sep="\t")
    appris = pd.read_csv(APPRIS_PATH, sep="\t", low_memory=False)
    digger = pd.read_csv(DIGGER_PATH, low_memory=False)
    tf_list = pd.read_csv(TF_LIST_PATH, sep="\t", header=None)

    results_path.mkdir(parents=True, exist_ok=True)
    print(f"Using {matrix_path} for {RUNS} runs per network. Results: {results_path}", flush=True)
    alternet_pipeline(
        transcript_data_cp=transcript_data,
        appris_df=appris,
        digger_df=digger,
        tf_list=tf_list,
        biomart=biomart,
        results_path=results_path,
        prefix=PREFIX,
        runs=RUNS,
    )
    print(f"AlterNet finished. Results are in {results_path}", flush=True)


if __name__ == "__main__":
    main()
