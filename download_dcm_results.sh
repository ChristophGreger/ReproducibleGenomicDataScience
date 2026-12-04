#!/usr/bin/env bash
# Restore the completed bs201 run to AlterNetCode/results/DCM/.
# Usage: bash download_dcm_results.sh
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
results_dir="$repo_dir/AlterNetCode/results/DCM"
file_id="1aNYo5o4Svvh69dkYYavVZQcCehiaBlxr"
archive_sha256="77e2c851afee43c82ec3751d60c524be0be1b57fe19be0a961614835299a791e"

if command -v sha256sum >/dev/null 2>&1; then
    sha256=(sha256sum)
else
    sha256=(shasum -a 256)
fi

check_results() (
    cd "$1" || return 1
    "${sha256[@]}" -c <<'CHECKSUMS'
998fbb82d569e61aaddc163a2ca41e35fb01315d6a4701f4417542747874ae94  DCM_ambigous.tsv
336097f8bfc94e09fdb342c4cef4722baa813f8ff89cb42cd92801dd6d8b9359  DCM_as_aware.tsv
e9104c42e5ef2dd302d4d5dc2b4546fbdeaf1e6ba45f275506378ba278f9037b  DCM_canonical.tsv
7cdde399c808c1276e4efae53dc388264888a9c07809b90b0f6f11556cdbdda7  DCM_consistent_both.tsv
4142783a5b3acccd22383a811a36c67c885a8c37c82041508bdb5487040a4c6a  DCM_filtering_tracker.yaml
06882e0a67153d84066863b9ff03ee4f724e23979dcfb7c3361dfb69c4562a30  DCM_likely_gene_specific.tsv
ea4421d437af9f66c4f90acf66e701a81fe0b63e1e2924ac99d55191d15226c3  DCM_likely_isoform_specific.tsv
f87fc524e24db3ae3814f3c80ee56a8b0f19d6aa2e37b1d665d332f2ed2d58ea  DCM_runtime.yaml
83e20895eb32bf96d626ee10129818ac4e0a3438e28d5d6e7adfff5dfba57fae  DCM_runtime_postprocessing.yaml
f213957b4404a0711ff50fcbcff6392b49886fbd99c8e4e9325469f39ddd84b4  DCM_unique_genes.tsv
67e4bda6e2b4c9a4457ceeb234713fe511b8fa0ecc180627999fecf66a45fd03  DCM_unique_isoforms.tsv
CHECKSUMS
)

mkdir -p "$results_dir"
if check_results "$results_dir" >/dev/null 2>&1; then
    printf 'All 11 DCM result files already match in %s\n' "$results_dir"
    exit 0
fi

work_dir="$(mktemp -d "$results_dir/.download.XXXXXX")"
trap 'rm -rf -- "$work_dir"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
cd "$work_dir"

printf 'Downloading the DCM results archive from Google Drive...\n'
curl --fail --location --retry 2 --connect-timeout 30 \
    "https://drive.usercontent.google.com/download?id=${file_id}&export=download&confirm=t" \
    --output results.tar.gz
printf '%s  results.tar.gz\n' "$archive_sha256" | "${sha256[@]}" -c
tar -xzf results.tar.gz
check_results "$work_dir"
mv -- DCM_* "$results_dir/"
printf 'Restored 11 verified DCM result files to %s\n' "$results_dir"
