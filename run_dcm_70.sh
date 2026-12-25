#!/usr/bin/env bash
# From a fresh clone: ./run_dcm_70.sh
set -euo pipefail
exec bash "$(dirname "${BASH_SOURCE[0]}")/run_dcm_filtered.sh" 70 "$@"
