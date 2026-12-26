# Reproducible Genomic Data Science

Seminar project reproducing **Figure 3E/F of AlterNet** using RNA-seq data from **166 MAGNet samples with dilated cardiomyopathy (DCM)**.

**Paper:** [AlterNet: Alternative splicing-aware gene regulatory network inference](https://doi.org/10.1101/2025.11.21.689745) · [Local PDF](Paper.pdf)

[`AlterNetCode/`](AlterNetCode/) contains a local copy of [the authors' code](https://github.com/bionetslab/alternet), based on commit [`ce1d35b`](https://github.com/bionetslab/alternet/commit/ce1d35b827f02917d0ceaf19eee037e5fb06d396).

Clone the repository and enter the project directory:

```bash
git clone https://github.com/ChristophGreger/ReproducibleGenomicDataScience.git
cd ReproducibleGenomicDataScience
```

## Run DCM with the 50% expression filter

The 50% run reproduced the paper's count of **55 isoforms in Figure 3E**. In Figure 3F we counted **230**, compared with **422** in the paper. [Compare all three expression filters](#figure-3ef-comparison) · [Open the 50% figure (PDF)](figure_reproduction/DCMdescriptive_isoform_50.pdf)

On Linux x86_64, run this from the freshly cloned repository.

```bash
./run_dcm_50.sh
```

The script starts a detached **tmux** session named `alternet50`. It downloads and verifies the five inputs, installs the Python and R environments, runs AlterNet ten times per network, performs postprocessing and plots Figure 3 A–F. It uses the **original DIGGER file** with BioMart and APPRIS 116. If needed, it installs Pixi and tmux locally without administrator rights. [System tools](environment.md#dcm-setup-and-execution) · [Input checksums](data.md#download-checksums)

The [50% matrix](Steps/Step3_CreatingTheMatrix/ReadMeFilteringandNormalization.md#50-expression-filter) retains APPRIS `protein_coding` transcripts with **TPM > 0 in at least 83 of 166 samples**. It contains 71,320 transcripts from 15,278 genes, including 7,266 TF isoforms.

| Action | Command |
| --- | --- |
| Attach to the session | `./run_dcm_50.sh --attach` |
| Follow the log | `tail -f AlterNetCode/results/DCM_50/run.log` |
| Resume in tmux after both networks were saved | `./run_dcm_50.sh --resume` |
| Rebuild plot inputs and plots after inference and postprocessing | `./run_dcm_50.sh --plots-only` |
| Repeat the sampling with R seeds 1–5 on the saved network | `./figure_reproduction/repeat_dcm_plots.sh --dcm50` |

Once the session starts, you can disconnect from SSH. To detach while viewing it, press **Ctrl+B**, then **D**. Check the last log entry for exit code 0. The networks and `DCMdescriptive_isoform.pdf` are in `AlterNetCode/results/DCM_50/`. A new full run writes to the same directory. The 70% and 90% runs have separate output paths.

Use `--resume` in the same clone if `DCM_canonical.tsv`, `DCM_as_aware.tsv` and `DCM_runtime.yaml` are all from the interrupted run. It preserves those files, repeats postprocessing and rebuilds Figure 3. The [recovery script](AlterNetCode/resume_dcm.py) groups edges by target gene in temporary files under `files/runtime/tmp/` to reduce memory use. It applies AlterNet's filters to each group and computes one 80th percentile across all groups. Output row order and indices can differ.

## Run DCM with the 70% expression filter

The full run on `bs201` took **15 h 08 min 55 s** and produced **6.47 GB** of results. Allow extra space for the inputs and Pixi environments. [Compare isoform counts with the paper](#figure-3ef-comparison) · [Open the 70% figure (PDF)](figure_reproduction/DCMdescriptive_isoform_70.pdf)

On Linux x86_64 with [Pixi, tmux and the usual command-line tools](environment.md#dcm-setup-and-execution) installed, run this single command from the repository root after cloning.

```bash
./run_dcm_70.sh
```

The [script](run_dcm_70.sh) starts a detached `alternet70` tmux session. It downloads and verifies five inputs, installs both Pixi environments, runs AlterNet ten times per network, prepares the plot tables and generates Figure 3 A–F. You can disconnect from SSH while it runs. No separate setup or raw read download is needed.

All DCM workflows use [dcm_env.sh](dcm_env.sh) to store the Pixi cache, R environment and temporary files under `files/runtime/` in this clone. The Python environment stays in `AlterNetCode/.pixi/`. Existing caches elsewhere are left alone.

All three runs use the same 166 samples and the same annotations. Only the required fraction of samples with **TPM > 0** for each APPRIS `protein_coding` transcript changes.

| Filter | Minimum positive samples | Transcripts | Genes | TF isoforms |
| --- | ---: | ---: | ---: | ---: |
| Original 90% | 150 | 24,397 | 11,347 | 2,409 |
| 70% | 117 | 46,974 | 14,036 | 4,786 |
| 50% | 83 | 71,320 | 15,278 | 7,266 |

Use `./run_dcm_70.sh --attach` to watch the run. Detach with **Ctrl+B**, then **D**. The session closes when the script finishes. Check the log at any time with

```bash
tail -f AlterNetCode/results/DCM_70/run.log
```

The last line reports the exit code. **0** means success. The networks, plot tables and **`DCMdescriptive_isoform.pdf`** are in `AlterNetCode/results/DCM_70/`. A new full run replaces the files there and appends to the log. To repeat just plot preparation and plotting after inference has finished, use `./run_dcm_70.sh --plots-only`. To run all stages in the foreground without tmux, use `./run_dcm_70.sh --foreground`.

For the optional five repeats of panels E/F with R seeds 1–5, run `./figure_reproduction/repeat_dcm_plots.sh --dcm70` after the main run. This reuses the 70% network, prints the empirical p-values and saves each set of plots in a separate directory under `files/runtime/tmp/`.

The original commands below still use the **90%** matrix, results and figure paths. [Matrix download and checksums](data.md#download-checksums) · [Rebuild the 70% matrix](Steps/Step3_CreatingTheMatrix/ReadMeFilteringandNormalization.md#70-expression-filter)

## Download the completed DCM results

The original **90%** run on `bs201.ur.de` took **about 8 hours**. To use its results directly, run the download script from the repository root. It uses Bash, `curl`, `tar` and either `sha256sum` or `shasum`.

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
(cd AlterNetCode && source ../dcm_env.sh && pixi run python -c "from alternet.runners.run_alternet import alternet_pipeline; print('Import OK')")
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
(cd AlterNetCode && source ../dcm_env.sh && pixi run python ../figure_reproduction/prepare_dcm_plot_inputs.py)
```

The script writes three files to `AlterNetCode/results/DCM/`.

- `transcript_mapper.tsv`
- `DCM_isoform_categories.tsv`
- `DCM_as_aware_annotated.tsv`

The first two files are tab-separated. The annotated network is comma-separated, following the authors' notebook. [Preparation script](figure_reproduction/prepare_dcm_plot_inputs.py)

## Plot Figure 3 for DCM

After preparing the three files above, run this command from the repository root on Ubuntu (x86_64).

```bash
(cd figure_reproduction && source ../dcm_env.sh && dcm_plot . 'source("descriptive_plots.R")')
```

On the first run, Pixi installs R 4.4.3 and the plotting packages from the lockfile into `files/runtime/cache/pixi/`. You only need Pixi and can run the whole step without administrator privileges. [Pixi installation](https://pixi.prefix.dev/latest/installation/)

The script reads the six DCM tables from `AlterNetCode/results/DCM/` and saves panels A–F in `figure_reproduction/DCMdescriptive_isoform.pdf`. Its `print()` call also creates `Rplots.pdf` in the same folder. The histograms and empirical p-values in E/F can vary between runs because the script samples without setting a seed. [Plot script](figure_reproduction/descriptive_plots.R) · [R environment](figure_reproduction/pixi.toml)

Details: [Data sources](data.md) · [Software environment](environment.md) · [Reproducibility log](reproducibility_log.md) · [Preprocessing steps](Steps/) 

## Reproduction Results

### 90% expression filter

We quantified 166 MAGNet DCM samples with kallisto. After `./setup_dcm.sh`, we ran `./run_dcm_tmux.sh` (ten repetitions per network, no fixed inference seed). We then ran `pixi run python ../figure_reproduction/prepare_dcm_plot_inputs.py` from `AlterNetCode/` and `pixi run plot` from `figure_reproduction/`.

![Reproduced DCM Figure 3 with all six panels A–F.](figure_reproduction/DCMdescriptive_isoform.png)

Panels A–D count source isoforms once per edge. Percentages for the selected bars are rounded to the nearest whole percent.

| Panel and source isoform characteristic | Published AS-aware | Published isoform-specific | Our AS-aware | Our isoform-specific |
| --- | ---: | ---: | ---: | ---: |
| A · Has a unique Pfam domain | 24% | 8% | 18% | 12% |
| B · Has a unique exon | 94% | 91% | 68% | 58% |
| C · APPRIS category MINOR | 25% | 43% | 34% | 43% |
| D · TRIFID score rounded to 1.0 | 68% | 50% | 59% | 50% |

The four contrasts agree in direction. Panel B differed most between studies (58% versus 91% in the isoform-specific network).

| Figure 3 panel | Published count | Our count | Published *p* | Our figure *p* | *p* in five repeats (seeds 1–5, in order) |
| --- | ---: | ---: | ---: | ---: | --- |
| E · unique domain | 55 | 22 | 0.001 | 0.986 | 0.988, 0.981, 0.985, 0.980, 0.986 |
| F · missing domain | 422 | 71 | 0.001 | 0.787 | 0.765, 0.773, 0.776, 0.764, 0.773 |

E/F count distinct non-principal transcription factor (TF) isoforms with a unique or missing Pfam domain relative to the gene's principal isoforms. Published counts come from the red lines. Each seeded run used the same network and 1,000 random subnetworks. Neither panel supported the reported enrichment. In F, our sampling pool contained 151 eligible isoforms. A typical published draw contained about 280. [Published Figure 3](Paper.pdf#page=5) · [Reproduced PDF](figure_reproduction/DCMdescriptive_isoform.pdf)

**Possible explanations**

- **Expression filter.** Section 4.2 specifies expression in at least 50% of samples. We followed the manuscript notebook's 90% cutoff. In our data this reduced the eligible TF isoforms from 7,266 to 2,409. [Filtering comparison](Steps/Step3_CreatingTheMatrix/ReadMeFilteringandNormalization.md) · [Manuscript notebook](https://github.com/bionetslab/alternet-manuscript/blob/8765f208d737944986ff76fd911afb8a72df3fad/python/preprocess_magnet.ipynb)
- **Expression scaling.** The released runner used unscaled TPMs. We followed the paper and standardized expression for both predictors and targets.
- **Reference and annotations.** The authors' notebook starts from precomputed TPMs. The exact kallisto reference and annotation releases for their DCM run remain unknown. We used Ensembl 116 for quantification, BioMart and APPRIS. The authors' bundled DIGGER file supplied Pfam annotations for 1,203 of our 2,409 TF isoforms. [Data sources and release checks](data.md#ensembl-version-provenance)
- **Sampling background.** The Figure 3 caption describes sampling from the filtered AS-aware network, while Section 4.3 specifies the unfiltered network. We used the filtered AS-aware network.

### 70% expression filter

We repeated the analysis on the same 166 DCM samples, lowering the minimum number of samples with TPM > 0 from 150 to 117. The observed counts moved closer to the published values but remained lower, especially in panel F.

[![DCM Figure 3 A–F at 70% expression prevalence. The red lines mark 42 isoforms in E and 183 in F.](figure_reproduction/DCMdescriptive_isoform_70.png)](figure_reproduction/DCMdescriptive_isoform_70.pdf)

### 50% expression filter

We used the threshold in [Section 4.2 of the paper](Paper.pdf#page=10). A transcript needed TPM > 0 in at least 83 of 166 samples. We kept the original DIGGER annotations. In the isoform-specific network, 1,514 distinct non-principal TF isoforms accounted for 3,959 of the 8,000 edges.

[![DCM Figure 3 A–F at 50% expression prevalence. The red lines mark 55 isoforms in E and 230 in F.](figure_reproduction/DCMdescriptive_isoform_50.png)](figure_reproduction/DCMdescriptive_isoform_50.pdf)

**Open the PDFs** · [90%](figure_reproduction/DCMdescriptive_isoform.pdf) · [70%](figure_reproduction/DCMdescriptive_isoform_70.pdf) · [50%](figure_reproduction/DCMdescriptive_isoform_50.pdf) · [Published Figure 3](Paper.pdf#page=5)

### Figure 3E/F comparison

The red dashed lines count **distinct non-principal TF isoforms** with at least one unique (E) or missing (F) Pfam domain relative to the principal isoforms of the same gene. Each isoform counts once per panel. The empirical *p*-values come from the saved figures.

| Expression filter | E · Unique domain | E · *p* | F · Missing domain | F · *p* |
| --- | ---: | ---: | ---: | ---: |
| 90% | 22 | 0.986 | 71 | 0.787 |
| 70% | 42 | 0.049 | 183 | 0.001 |
| **50%** | **55** | **0.001** | **230** | **0.001** |
| [Paper](Paper.pdf#page=5) | 55 | 0.001 | 422 | 0.001 |

**Panel E.** At 50%, both the count and the reported *p*-value matched the paper. For 39 of our 55 isoforms (70.9%), the principal isoforms had no recorded Pfam domain. In these cases, the annotation alone cannot establish that the domain is biologically unique.

**Sampling stability.** We repeated the sampling on each saved network with R seeds 1–5 and 1,000 random subnetworks per seed. At 90%, neither panel showed enrichment. At 70%, panel E ranged from *p* = 0.042 to 0.056, falling below 0.05 in two of five repeats. Panel F gave *p* = 0.001 throughout. At **50%**, **both panels gave *p* = 0.001 in all five repeats**. [70% results by seed](reproducibility_log.md#15-december-2026--figure-3-with-the-70-expression-filter) · [50% results and annotation checks](reproducibility_log.md#26-december-2026--figure-3-with-the-50-expression-filter)

## AI Declaration

Of course, almost none of the documentation or scripts here were written by hand; they were created with AI assistance. I always gave precise instructions for everything, though, except for the script documentation, which is clearly marked as ChatGPT stuff. But I do understand all of it myself (except for that one marked bit, which I don't use but am leaving in for the future). It was still very much work, and I've already gone way beyond the scope of this seminar.
