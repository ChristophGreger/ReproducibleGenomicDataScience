#!/usr/bin/env bash
# Run the published DCM plotting script once for each of the five R seeds.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
plot_dir="$PWD"
if [[ $# == 0 ]]; then
    results=DCM
elif [[ $# == 1 && ( $1 == --dcm50 || $1 == --dcm70 ) ]]; then
    results="DCM_${1#--dcm}"
else
    printf 'Usage: %s [--dcm50 | --dcm70]\n' "$0" >&2
    exit 2
fi

# Give each seed the same relative input path while keeping its PDFs separate.
source ../dcm_env.sh
dcm_ensure_pixi
work_dir=$(mktemp -d "$TMPDIR/plot-repeats.XXXXXX")
mkdir -p "$work_dir/AlterNetCode/results"
ln -s "$plot_dir/../AlterNetCode/results/$results" "$work_dir/AlterNetCode/results/DCM"
printf 'Reading tables from AlterNetCode/results/%s/\n' "$results"
printf 'Plot output directory: %s\n' "$work_dir"

for seed in 1 2 3 4 5; do
    mkdir "$work_dir/$seed"
    dcm_plot "$work_dir/$seed" '
        args <- commandArgs(trailingOnly = TRUE)
        setwd(args[1])
        seed <- as.integer(args[2])
        set.seed(seed)
        source(args[3])
        print(c(seed = seed, E = emp.p, F = emp.p.missing))
    ' "$work_dir/$seed" "$seed" "$plot_dir/descriptive_plots.R"
done
