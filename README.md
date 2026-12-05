# Reproducible Genomic Data Science

Seminar project reproducing **Figure 3E/F of AlterNet** using RNA-seq data from **166 MAGNet samples with dilated cardiomyopathy (DCM)**.

**Paper:** [AlterNet: Alternative splicing-aware gene regulatory network inference](https://doi.org/10.1101/2025.11.21.689745) · [Local PDF](Paper.pdf)

[`AlterNetCode/`](AlterNetCode/) contains a local copy of [the authors' code](https://github.com/bionetslab/alternet), based on commit [`ce1d35b`](https://github.com/bionetslab/alternet/commit/ce1d35b827f02917d0ceaf19eee037e5fb06d396).

Clone the repository and enter the project directory:

```bash
git clone https://github.com/ChristophGreger/ReproducibleGenomicDataScience.git
cd ReproducibleGenomicDataScience
```

## Download the completed DCM results

The full run on `bs201.ur.de` took **about 8 hours**. To use its results directly, run the download script from the repository root. It uses Bash, `curl`, `tar` and either `sha256sum` or `shasum`.

```bash
./download_dcm_results.sh
```

The script downloads the **985 MB** archive from Google Drive without signing in and creates `AlterNetCode/results/DCM/`. Its **11 files** occupy **3.34 GB** once extracted. The two full network tables are `DCM_canonical.tsv` and `DCM_as_aware.tsv`. Allow about **4.4 GB** of free space for a fresh download. [Download script](download_dcm_results.sh) · [Google Drive archive](https://drive.google.com/file/d/1aNYo5o4Svvh69dkYYavVZQcCehiaBlxr/view?usp=drivesdk)

If all eleven local files already match their SHA-256 checksums, the script skips the download. If a file is missing or differs, it downloads the full archive, verifies the archive and each extracted file, then restores all eleven files to the results directory.

## Set up and run DCM

Install the [external DCM tools](environment.md#dcm-setup-and-execution), including [Pixi](https://pixi.prefix.dev/latest/installation/). The supported platform is Linux x86_64.

From the repository root:

```bash
./setup_dcm.sh
```

This downloads the prepared DCM inputs into `files/` and all five original AlterNet example files into `AlterNetCode/data/` from Google Drive, then installs AlterNet with Pixi. The data files are not tracked in Git. Downloads are checked against SHA-256 checksums, and existing files with matching checksums are skipped.

To download the inputs without installing the environment, run `bash download_dcm_inputs.sh` from the repository root.

See [Rebuilding the inputs](environment.md#rebuilding-the-inputs) for the preprocessing setup and the storage and network constraints of the available university machines.

## Initial test

Check that the pipeline imports successfully:

```bash
(cd AlterNetCode && pixi run python -c "from alternet.runners.run_alternet import alternet_pipeline; print('Import OK')")
```

## Run

```bash
./run_dcm_tmux.sh
tmux attach -t alternet
```

Detach with **Ctrl+B**, release both keys, then press **D**. Results are saved in `AlterNetCode/results/DCM/`.

## Prepare the DCM inputs for Figure 3

The script uses `DCM_as_aware.tsv` and `DCM_unique_isoforms.tsv` from your own DCM run or from the [completed results download](#download-the-completed-dcm-results). Run `./setup_dcm.sh` if you still need the filtered TPM matrix, the annotation files or the AlterNet Python environment.

From the repository root, run

```bash
(cd AlterNetCode && pixi run python ../figure_reproduction/prepare_dcm_plot_inputs.py)
```

The script writes three files to `AlterNetCode/results/DCM/`.

- `transcript_mapper.tsv`
- `DCM_isoform_categories.tsv`
- `DCM_as_aware_annotated.tsv`

The first two files are tab-separated. The annotated network is comma-separated, following the authors' notebook. [Preparation script](figure_reproduction/prepare_dcm_plot_inputs.py)

## Plot Figure 3 for DCM

After preparing the three files above, run this command from the repository root on Ubuntu (x86_64).

```bash
(cd figure_reproduction && pixi run plot)
```

On the first run, Pixi installs R 4.4.3 and the plotting packages from the lockfile into your user cache. You only need Pixi and can run the whole step without administrator privileges. [Pixi installation](https://pixi.prefix.dev/latest/installation/)

The script reads the six DCM tables from `AlterNetCode/results/DCM/` and saves panels A–F in `figure_reproduction/DCMdescriptive_isoform.pdf`. Its `print()` call also creates `Rplots.pdf` in the same folder. The histograms and empirical p-values in E/F can vary between runs because the script samples without setting a seed. [Plot script](figure_reproduction/descriptive_plots.R) · [R environment](figure_reproduction/pixi.toml)

Details: [Data sources](data.md) · [Software environment](environment.md) · [Reproducibility log](reproducibility_log.md) · [Preprocessing steps](Steps/) 

## AI Declaration

Of course, almost none of the documentation or scripts here were written by hand; they were created with AI assistance. I always gave precise instructions for everything, though, except for the script documentation, which is clearly marked as ChatGPT stuff. But I do understand all of it myself (except for that one marked bit, which I don't use but am leaving in for the future). It was still very much work, and I've already gone way beyond the scope of this seminar.
