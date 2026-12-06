#!/usr/bin/env bash
# Run the published DCM plotting script once for each of the five R seeds.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
plot_dir="$PWD"
work_dir=$(mktemp -d)
ln -s "$plot_dir/../AlterNetCode" "$work_dir/AlterNetCode"
printf 'Plot output directory: %s\n' "$work_dir"

for seed in 1 2 3 4 5; do
    mkdir "$work_dir/$seed"
    pixi run Rscript --vanilla -e '
        args <- commandArgs(trailingOnly = TRUE)
        setwd(args[1])
        seed <- as.integer(args[2])
        set.seed(seed)
        source(args[3])
        print(c(seed = seed, E = emp.p, F = emp.p.missing))
    ' "$work_dir/$seed" "$seed" "$plot_dir/descriptive_plots.R"
done
