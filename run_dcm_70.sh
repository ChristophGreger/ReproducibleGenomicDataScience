#!/usr/bin/env bash
# From a fresh clone: ./run_dcm_70.sh
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
session=alternet70
results=AlterNetCode/results/DCM_70
log="$results/run.log"

if [[ $# -gt 1 || ( $# == 1 && $1 != --foreground && $1 != --plots-only ) ]]; then
    printf 'Usage: %s [--foreground | --plots-only]\n' "$0" >&2
    exit 2
fi

if ! command -v pixi >/dev/null; then
    printf 'Please install Pixi first: https://pixi.prefix.dev/latest/installation/\n' >&2
    exit 1
fi

if [[ $# == 0 ]]; then
    if ! command -v tmux >/dev/null; then
        printf 'Please install tmux or run %s --foreground\n' "$0" >&2
        exit 1
    fi
    if tmux has-session -t "=$session" 2>/dev/null; then
        printf 'Already running. Attach with: tmux attach -t %s\n' "$session"
        exit 0
    fi
    mkdir -p "$results"
    touch "$log"
    tmux new-session -d -s "$session" -c "$PWD" \
        env "PATH=$PATH" bash ./run_dcm_70.sh --foreground
    printf 'Started DCM 70%%. Attach with: tmux attach -t %s\n' "$session"
    printf 'Follow the log with: tail -f %s\n' "$log"
    exit 0
fi

mkdir -p "$results"
# The tmux session check alone cannot see a foreground run.
if command -v flock >/dev/null; then
    exec 9>>"$log"
    if ! flock -n 9; then
        printf 'Another process is using %s. Check %s\n' "$results" "$log" >&2
        exit 1
    fi
fi

finish() {
    local status=$?
    printf '\n[%s] DCM 70%% finished (exit code %s).\n' "$(date -u)" "$status" | tee -a "$log"
}
trap finish EXIT

{
    printf '\n[%s] DCM 70%% (%s): TPM > 0 in at least 117 of 166 samples.\n' "$(date -u)" "$1"
    source ./dcm_env.sh
    printf 'Pixi cache: %s\nTemporary files: %s\n' "$PIXI_CACHE_DIR" "$TMPDIR"
    if [[ $1 == --plots-only ]]; then
        for table in DCM_as_aware.tsv DCM_unique_isoforms.tsv DCM_likely_isoform_specific.tsv; do
            if [[ ! -s "$results/$table" ]]; then
                printf 'Missing %s/%s. Complete the 70%% inference first.\n' "$results" "$table" >&2
                exit 1
            fi
        done
    fi

    bash ./download_dcm_inputs.sh --dcm70
    bash ./install_alternet.sh
    (cd figure_reproduction && pixi install)

    if [[ $1 == --foreground ]]; then
        printf '\nRunning AlterNet (10 repetitions per network)...\n'
        (cd AlterNetCode && pixi run python -u run_dcm.py --dcm70)
    fi

    printf '\nPreparing Figure 3 inputs...\n'
    (cd AlterNetCode && pixi run python -u ../figure_reproduction/prepare_dcm_plot_inputs.py --dcm70)
    printf '\nPlotting Figure 3...\n'
    (cd figure_reproduction && dcm_plot "../$results" 'source("descriptive_plots.R")' --dcm70)
    printf 'Figure saved to %s/DCMdescriptive_isoform.pdf\n' "$results"
} 2>&1 | tee -a "$log"
