#!/usr/bin/env bash
# Source in the process running Pixi, including inside existing tmux servers.
dcm_runtime="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd -P)/files/runtime"
export XDG_CACHE_HOME="$dcm_runtime/cache"
export PIXI_CACHE_DIR="$XDG_CACHE_HOME/pixi"
export RATTLER_CACHE_DIR="$PIXI_CACHE_DIR"
export TMPDIR="$dcm_runtime/tmp" TEMP="$dcm_runtime/tmp" TMP="$dcm_runtime/tmp"
export DASK_TEMPORARY_DIRECTORY="$dcm_runtime/dask"
export MPLCONFIGDIR="$XDG_CACHE_HOME/matplotlib" NUMBA_CACHE_DIR="$XDG_CACHE_HOME/numba"
mkdir -p "$PIXI_CACHE_DIR" "$TMPDIR" "$DASK_TEMPORARY_DIRECTORY"

# Prefer a system Pixi. On the workstation a fresh clone can also bootstrap
# the pinned Linux binary locally without modifying the user's shell or home.
dcm_ensure_pixi() {
    if command -v pixi >/dev/null 2>&1; then
        return
    fi
    if [[ "$(uname -s)-$(uname -m)" != Linux-x86_64 ]]; then
        printf 'Automatic Pixi installation requires Linux x86_64.\n' >&2
        return 1
    fi
    local bin="$dcm_runtime/bin" temp
    local sha=7aed9ee27a0570cd53b7d59d213a303fbe0a61b879928393ce394951bae4b1c7
    mkdir -p "$bin"
    if [[ ! -x "$bin/pixi" ]] || [[ "$(sha256sum "$bin/pixi" | awk '{print $1}')" != "$sha" ]]; then
        printf 'Installing Pixi 0.86.0 in %s\n' "$bin"
        temp="$(mktemp "$bin/pixi.XXXXXX")"
        if ! curl -fsSL --retry 2 --connect-timeout 30 --proto '=https' \
            https://github.com/prefix-dev/pixi/releases/download/v0.86.0/pixi-x86_64-unknown-linux-musl \
            --output "$temp" || [[ "$(sha256sum "$temp" | awk '{print $1}')" != "$sha" ]]; then
            rm -f -- "$temp"
            printf 'Could not download and verify Pixi.\n' >&2
            return 1
        fi
        chmod +x "$temp"
        mv -f -- "$temp" "$bin/pixi"
    fi
    export PATH="$bin:$PATH"
}

# Run from figure_reproduction/. R rejects spaces in TMPDIR and the Conda
# launcher cannot quote a prefix with spaces. In that case start R directly
# with a relative temp path in the directory where the plot script finishes.
dcm_plot() {
    local output="$1"
    shift
    if [[ $dcm_runtime != *" "* ]]; then
        pixi run Rscript --vanilla -e "$@"
    else
        pixi run bash -c '
            export R_HOME="$CONDA_PREFIX/lib/R" TMPDIR=. DCM_PLOT_SOURCE="$PWD"
            export R_SHARE_DIR="$R_HOME/share" R_INCLUDE_DIR="$R_HOME/include" R_DOC_DIR="$R_HOME/doc"
            cd "$1" || exit 1
            exec "$R_HOME/bin/exec/R" --vanilla --slave -e "setwd(Sys.getenv(\"DCM_PLOT_SOURCE\"))" -e "$2" --args "${@:3}"
        ' bash "$output" "$@"
    fi
}
