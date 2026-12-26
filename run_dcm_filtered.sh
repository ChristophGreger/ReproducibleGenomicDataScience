#!/usr/bin/env bash
# Shared setup, inference and Figure 3 pipeline for the two expression cutoffs.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
case ${1:-} in
    50) minimum=83 ;;
    70) minimum=117 ;;
    *) printf 'Expected expression cutoff 50 or 70.\n' >&2; exit 2 ;;
esac
cutoff=$1
shift
flag="--dcm$cutoff"
launcher="./run_dcm_${cutoff}.sh"
session="alternet$cutoff"
results="AlterNetCode/results/DCM_$cutoff"
log="$results/run.log"

mode=${1:-}
if [[ $# -gt 1 || ( $# == 1 && $mode != --foreground && $mode != --resume &&
                    $mode != --resume-foreground && $mode != --plots-only && $mode != --attach ) ]]; then
    printf 'Usage: %s [--attach | --foreground | --resume | --plots-only]\n' "$launcher" >&2
    exit 2
fi

if [[ $mode == --resume || $mode == --resume-foreground ]]; then
    for table in DCM_canonical.tsv DCM_as_aware.tsv DCM_runtime.yaml; do
        if [[ ! -s "$results/$table" ]]; then
            printf 'Cannot resume: missing or empty %s/%s. No inference started.\n' "$results" "$table" >&2
            exit 1
        fi
    done
fi

source ./dcm_env.sh
if [[ $# == 0 || $mode == --resume || $mode == --attach ]]; then
    tmux_cmd=(tmux)
    if ! command -v tmux >/dev/null 2>&1; then
        dcm_ensure_pixi
        tmux_cmd=(pixi exec --spec tmux -- tmux)
    fi
    if [[ $mode == --attach ]]; then
        exec "${tmux_cmd[@]}" attach -t "$session"
    fi
    if "${tmux_cmd[@]}" has-session -t "=$session" 2>/dev/null; then
        printf 'Already running. Attach with: %s --attach\n' "$launcher"
        exit 0
    fi
    mkdir -p "$results"
    touch "$log"
    task=--foreground
    if [[ $mode == --resume ]]; then
        task=--resume-foreground
    fi
    "${tmux_cmd[@]}" new-session -d -s "$session" -c "$PWD" \
        env "PATH=$PATH" bash "$launcher" "$task"
    printf 'Started DCM %s%% in tmux session %s. Attach with: %s --attach\n' "$cutoff" "$session" "$launcher"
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
    printf '\n[%s] DCM %s%% finished (exit code %s).\n' "$(date -u)" "$cutoff" "$status" | tee -a "$log"
}
trap finish EXIT

{
    printf '\n[%s] DCM %s%% (%s): TPM > 0 in at least %s of 166 samples.\n' "$(date -u)" "$cutoff" "$mode" "$minimum"
    dcm_ensure_pixi
    printf 'Pixi cache: %s\nTemporary files: %s\n' "$PIXI_CACHE_DIR" "$TMPDIR"
    if [[ $mode == --plots-only ]]; then
        for table in DCM_as_aware.tsv DCM_unique_isoforms.tsv DCM_likely_isoform_specific.tsv; do
            if [[ ! -s "$results/$table" ]]; then
                printf 'Missing %s/%s. Complete the %s%% inference first.\n' "$results" "$table" "$cutoff" >&2
                exit 1
            fi
        done
    fi

    bash ./download_dcm_inputs.sh "$flag"
    bash ./install_alternet.sh
    (cd figure_reproduction && pixi install)

    if [[ $mode == --resume-foreground ]]; then
        printf '\nResuming AlterNet postprocessing from both saved networks...\n'
        (cd AlterNetCode && pixi run python -u resume_dcm.py "$flag")
    elif [[ $mode == --foreground ]]; then
        printf '\nRunning AlterNet (10 repetitions per network)...\n'
        (cd AlterNetCode && pixi run python -u run_dcm.py "$flag")
    fi

    printf '\nPreparing Figure 3 inputs...\n'
    (cd AlterNetCode && pixi run python -u ../figure_reproduction/prepare_dcm_plot_inputs.py "$flag")
    printf '\nPlotting Figure 3...\n'
    (cd figure_reproduction && dcm_plot "../$results" 'source("descriptive_plots.R")' "$flag")
    printf 'Figure saved to %s/DCMdescriptive_isoform.pdf\n' "$results"
} 2>&1 | tee -a "$log"
