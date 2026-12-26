# Reproducibility log

This log follows my attempt to reproduce Figure 3E/F of AlterNet for the 166 MAGNet samples from donors with dilated cardiomyopathy (DCM). Dates are local to Berlin.

## 25–31 October 2026 · Planning the reproduction

- Read the paper, chose Figure 3E/F, and wrote the plan. We worked out which network edges go into the plots, how APPRIS identifies principal isoforms, and how DIGGER supplies exon and domain information. [Paper](Paper.pdf) · [Plan](Reproduction%20Plan/Greger_Christoph_Plan.pdf) · `ffd77fd`, `65e09bc`
- The caption says to sample from a filtered network. The methods say to use the unfiltered network. We planned to start with the filtered one. The manuscript code also narrows the background to edges from non-principal isoforms and calculates the p-value differently.
- Looked for the DCM inputs. GEO had processed gene expression, and the notebooks loaded a private transcript TPM matrix. BioMart was temporarily inaccessible. With no documented Kallisto reference or commands, I decided to quantify the original MAGNet reads.
- Checked how AlterNet uses multiple cores. Dask splits target genes across workers. The two networks and ten repeats per network run in sequence. The example runner uses private paths, so we prepared a separate configurable runner and benchmark.
- Discussed local RAM, Google Cloud and AWS, storage and transfer costs. Full DCM scaling stayed unmeasured. Added `.gitignore` to keep large local files out of Git. `7c43cd5`

## 1 November 2026 · Getting the reads and building the index

- Selected DCM in the NCBI Run Selector for MAGNet (`PRJNA595151`) and saved the **166 run IDs**. Discussed download limits and cloud access. A ChatGPT-written script used the public SRA Toolkit and ran six downloads at a time. All 166 succeeded on their first recorded attempt. [Download instructions](Steps/Step1_Downloading_Sequences/ReadMe.md) · `8c0e622`
- Installed kallisto 0.52.0 through Homebrew. Checked which reference to use and chose the complete human cDNA file, which includes both coding and non-coding transcripts. 
- Built the index in the terminal with eight threads. The finished index passed inspection and contained **670,670 transcripts**. [Index instructions](Steps/Step2_Kallisto/ReadMe.md) · `b0454dd`

## 1–3 November 2026 · Quantifying the samples

- Estimated the temporary disk space needed to unpack the largest SRA file. The processing script unpacks and quantifies one sample at a time, then deletes the temporary FASTQs. I used eight threads and chose `--rf-stranded` based on the library protocol.
- During monitoring, kallisto sometimes used only one CPU core. We traced that to its expression estimation step. The first TPM tables looked empty because they began with zeros. We checked three tables against kallisto's HDF5 output and confirmed they contained valid TPMs.
- Run `SRR10677035` was interrupted on 2 November. The next morning, processing resumed and skipped the completed samples. Verified all **166 abundance tables** and kept the original SRA files. [Quantification instructions](Steps/Step2_Kallisto/ReadMe.md) · `3f501bc`

## 3–4 November 2026 · Trying Linux and comparing alternatives

- My Linux `pixi install` failed. SignifiKANTE required `distributed` 2025.11.0, while Pixi selected 2025.10.0. The subsequent SignifiKANTE/`distributed` dependency changes resolved this version conflict, and `pixi install` then succeeded on Linux.
- Compared running on a workstation, in the cloud, or on Colab. These discussions did not produce a full DCM benchmark.

## 8 November 2026 · Installing the project copy of AlterNet

- Copied the authors' code into `AlterNetCode/` so I could edit and track it here. Kept the bundled APPRIS and DIGGER files. The notebook needed a separate Jupyter frontend (which I ignored. I won't use Jupyter notebooks as they are crap). Documented `pixi install` and changed the SignifiKANTE download from SSH to HTTPS so it works without a GitHub SSH key. `a5b7e5c`, `8495488`, `a25f6dd`


## 8–9 November 2026 · Building and filtering the matrix

- Checked what suffixes like `.1` and `.5` mean. The GTEx loader strips them, but our MAGNet samples use a separate workflow. I downloaded BioMart for Ensembl 116, the same release as our Kallisto index, to assign a gene ID to each transcript. We checked the versions before removing the suffixes for AlterNet.
- The BioMart download was already tab-separated. Used ChatGPT-written scripts to prepare it and combine the 166 sample tables. The combined matrix had **670,670 rows**. We checked all gene mappings and compared three columns with their source TPMs. [Matrix instructions](Steps/Step3_CreatingTheMatrix/ReadMe.md) · `f137f14`
- The GTEx code filters by gene type, but one gene can produce both coding and non-coding transcripts. I downloaded a second BioMart export and found that the gene and transcript types differed for **160,176 transcripts**. We tested filtering with the BioMart transcript type and scaling the TPMs separately.
- The authors' MAGNet notebook uses APPRIS for the coding filter. After the download page initially failed to load, I obtained the full Ensembl 116 APPRIS table. We kept only transcripts listed with `Transcript type` exactly equal to `protein_coding`. **277,916 transcripts** passed this step, and **71,320** passed the subsequent 50% expression cutoff. [MAGNet notebook](AlterNetCode/src/alternet/tutorials/preprocess_magnet_minimal.ipynb) · `b737822`
- Checked the data passed to training in the minimal example. The paper describes training on Z-scores. The runner sends raw TPMs to GRNBoost2 and uses Z-scores later for correlations. Kept raw TPMs in the saved matrix. [Runner](AlterNetCode/src/alternet/runners/run_alternet.py)
- Compared the paper's 50% cutoff with the manuscript notebook's 90%. I chose **90%** to cut the workload. We counted only sample columns and required positive TPM in at least 150 of 166 samples. The verified output has **24,397 transcripts from 11,347 genes**, including **2,409 TF isoforms** (down from 7,266 at 50%). [Filtering instructions](Steps/Step3_CreatingTheMatrix/ReadMeFilteringandNormalization.md) · `95beb19`

## 9 November 2026 · Checking annotation versions

- ChatGPT checked the candidate Ensembl releases for me to identify the source versions of the authors' bundled BioMart and APPRIS files. The files match Ensembl **112** and **113**, respectively. I could not determine which Ensembl release the authors used for their original Kallisto reference.
- The authors' [example workflow](AlterNetCode/README.md#minimal-working-example) combines those BioMart and APPRIS files with DIGGER from Ensembl **99**. Across the bundled files, **2,311 of 9,012** TF transcripts mapped by BioMart and marked `protein_coding` in APPRIS lack Pfam annotations in DIGGER. The authors therefore faced the same annotation coverage problem with these inputs. The extent of this gap in the original DCM run is unknown.
- Kept BioMart and APPRIS **116** for our data. The older APPRIS file misses 1,034 TF isoforms in our matrix. The TF list uses gene names and maps through BioMart. We found no DIGGER export for Ensembl 116. Since the authors' workflow used the same DIGGER file, we accepted its coverage for the reproduction and kept the bundled **Ensembl 99** file. It supplies domain annotations for **1,203 of 2,409 TF isoforms**.

  In the future, I could look more closely at which domain annotations [Ensembl 116 BioMart](https://jun2026.archive.ensembl.org/biomart/martview) can export and whether its isoform-level Pfam annotations would be a suitable alternative for Figure 3E/F. For now, I am using the bundled Ensembl **99** DIGGER file for the reproduction.

- The filtered DCM matrix is ready. The full DCM network run and reproduction of Figure 3E/F remain open.

## 10 November 2026 · Checking the bundled DIGGER version

- I asked ChatGPT to check whether the exon and Pfam annotations in AlterNet's bundled `digger_data.csv` came from Ensembl 99 BioMart, as stated in the DIGGER paper's “Mapping of protein domains to exons” section. [DIGGER paper](https://pmc.ncbi.nlm.nih.gov/articles/PMC7778957/) 
- I asked ChatGPT to compare the annotations per transcript against the archived Ensembl data. In BioMart **99**, **61** of the DIGGER transcript IDs were absent. Among the shared transcripts, **331** had different exon ID sets and **54** had different Pfam ID sets. Ensembl **98** matched the exon IDs, Pfam IDs, and Pfam start and end positions exactly for **all 67,552 transcripts** in the bundled file. The Ensembl 99 attribution is wrong for this file 🙂. 
- AlterNet drops all DIGGER columns except `Transcript stable ID`, `Exon stable ID`, `Exon rank in transcript`, and `Pfam ID`. The exon rank survives the import and goes unused afterwards 🙂. [AlterNet annotation code](AlterNetCode/src/alternet/annotation.py)
- The further I get, the funnier it gets. I used to wonder how people caught all these little details before LLMs. Turns out they just didn't, lol.
- I realised that I can get the required exon and Pfam annotations for our Ensembl **116** reference directly from BioMart. Using DIGGER for this part of AlterNet seems like a pointless detour, since AlterNet only uses the annotations that DIGGER originally obtained from BioMart.
- I have decided to use **Ensembl 116 BioMart** for the exon and Pfam annotations too. Keeping everything on the same annotation release seems much more sensible, and getting the data is straightforward now that I know my way around Ensembl. I will make a small change to AlterNet's import code to handle the BioMart file format.
- I tried downloading the exon and Pfam annotations from Ensembl 116 BioMart, but the export cut off in the middle of a row. Ensembl seems to be having an issue, so I will try again tomorrow.

## 11 November 2026 · Trying a direct BioMart download

- I tried downloading the full Ensembl 116 exon/Pfam export directly with `curl`, using BioMart's completion stamp. It aborted at around **90 MB** with an HTTP/2 error before `[success]`. Both the browser and direct downloads have now failed. The full export appears too large to download reliably this way. [BioMart download documentation](https://jun2026.archive.ensembl.org/info/data/biomart/biomart_restful.html)
- I switched to downloading the official Ensembl 116 BioMart database tables and asked ChatGPT to document the reconstruction in Step 4. The scripts verify Ensembl's published checksums, read the column definitions from the SQL schema, and join the exon, translation, and Pfam tables. ChatGPT ran the full download and reconstruction successfully. The verified output is already saved at [`files/special_files/biomart_exons_pfam_ensembl116.tsv`](files/special_files/biomart_exons_pfam_ensembl116.tsv), with **7,525,629 data rows** for **382,428 transcripts**, occupying **292,209,341 bytes** (about 292 MB). The source archives are in `files/special_files/ensembl_mart_116/`. [Step 4 instructions and Ensembl documentation](Steps/Step4_DownloadingCreatingOwnDIGGER/README.md)
- I would have preferred to use BioMart's email-notified download directly, without ChatGPT. Ensembl seems to have persistent technical problems that remain unresolved. Registration and login also did not work for me.
- I asked ChatGPT to run the same reconstruction with **Ensembl 98** and compare the relevant data with AlterNet's bundled DIGGER file. The exon and Pfam ID sets matched exactly for all **67,552 DIGGER transcripts**. ChatGPT found that selecting transcripts on chromosomes **1–22, X and Y** with at least one Pfam ID reproduced exactly the DIGGER transcript selection. It attributed the additional transcripts in the full BioMart export to these filters and explained that keeping transcripts without Pfam hits can change AlterNet's comparisons.
- I have decided to use the original [`digger_data.csv`](AlterNetCode/data/digger_data.csv) supplied with AlterNet for the reproduction after all. I do not yet fully understand ChatGPT's reconstruction and the consequences of the different annotation filters well enough. Evaluating a correctly version-matched **Ensembl 116** annotation file and its handling of missing Pfam hits could be an extension later in the seminar.

## 11 November 2026 · Using standardized values for network inference

- I asked ChatGPT to change both AlterNet runners so the gene-level network uses the existing standardized gene matrix and the AS-aware network combines standardized TF transcript and gene matrices. The code changes are very small and trivial, changing just two lines in each runner to use the already computed scaled matrices. Transcript TPMs are summed per gene before scaling. `StandardScaler` calculates Z-scores for each gene or transcript across samples. Isoform abundance categories continue to use TPM-based expression percentages. [Pipeline runner](AlterNetCode/src/alternet/runners/run_alternet.py) · [Alternative runner](AlterNetCode/src/alternet/runners/infer_nets.py)

## 11 November 2026 · Preparing the DCM run

- I asked ChatGPT to create a simple [`run_dcm.py`](AlterNetCode/run_dcm.py) with the agreed input paths already set. It loads our filtered DCM TPM matrix, BioMart and APPRIS **116**, and AlterNet's original DIGGER file and TF list. The script starts the pipeline with **10 runs per network** and writes results to `AlterNetCode/results/DCM/` with the prefix `DCM`. I can start it from the `AlterNetCode/` directory with `pixi run python run_dcm.py`.

## 12 November 2026 · Automating setup and starting DCM in tmux

- I gave ChatGPT detailed instructions to write the download, installation, setup and tmux scripts. [`download_dcm_inputs.sh`](download_dcm_inputs.sh) downloads only our filtered DCM TPM matrix, BioMart **116** and APPRIS **116** from my Google Drive into the required directories. It verifies SHA256 checksums and skips files that already match. The original DIGGER file and TF list are already included in the repository.
- At my request, download and installation remain separate: [`install_alternet.sh`](install_alternet.sh) runs `pixi install` in `AlterNetCode/`, and [`setup_dcm.sh`](setup_dcm.sh) calls the download script first and the installation script afterwards. Its final message suggests `./run_dcm_tmux.sh` as the next step.
- [`run_dcm_tmux.sh`](run_dcm_tmux.sh) starts the DCM analysis in a detached tmux session named `alternet`, so it can continue after disconnecting from SSH. I can view the output with `tmux attach -t alternet`. Usage is documented in the [README](README.md#set-up-and-run-dcm).

## 13 November 2026 · Starting the full DCM run

- I started the full DCM analysis today. The run is in progress and is expected to take approximately **10 hours** in total.
- The authors used **48 CPU cores (96 hardware threads)** and approximately **500 GB RAM**. My run uses the workstation `bs201.ur.de` with **Debian 12 (Bookworm)**, an **Intel Xeon w3-2435** and **64 GB RAM**. Observed memory usage is currently only about **7 GB**, so the large amount of RAM available to the authors does not appear necessary for my current DCM configuration.

## 14 November 2026 · Testing preprocessing on Linux

- A short test in a **Docker container on my Mac** confirmed that the SRA download, FASTQ extraction and kallisto steps also work on Linux: **Ubuntu 24.04.5 LTS (x86_64)**, **Python 3.12.3**, **SRA Toolkit 3.4.1** (`prefetch`, `fasterq-dump`, `fastq-dump`) and **kallisto 0.52.0**. The full dataset was not rerun as it would again take months and wouldn't change anything. 

## 14 November 2026 · Moving the original AlterNet data to Google Drive

- On my explicit instruction, ChatGPT uploaded all five files from `AlterNetCode/data/` to [Google Drive](https://drive.google.com/drive/folders/1p0U4Lhh7bhk_Rjd-Cs-RZUGlXKb0laK3): the original TF list, APPRIS table, BioMart mapping, DIGGER table and minimal NF TPM matrix. Together they occupy **128,510,671 bytes** (about 129 MB). 
- At my request, ChatGPT removed these files from Git tracking and added the data directory to `.gitignore`. The local copies remain at their original paths; earlier Git commits still contain the previously tracked copies. [`download_dcm_inputs.sh`](download_dcm_inputs.sh) now downloads all five files alongside the three prepared DCM inputs, verifies their SHA-256 checksums and skips files that already match. [`setup_dcm.sh`](setup_dcm.sh) downloads all eight inputs before installing AlterNet. [Data and checksums](data.md#download-checksums)
- Once again, I find it very funny that we are told in the seminar not to upload large files to GitHub, while the authors of the actual paper of course do exactly that. I am now following that rule by keeping the data in Google Drive and excluding the downloaded copies from Git. 

## 4 December 2026 · Recording the completed DCM run

- After the workstation reset, I reran AlterNet on `bs201.ur.de` for all **166 DCM samples**, with ten repetitions each for the canonical and AS-aware networks. The full run finished successfully and took **about 8 hours**. AlterNet recorded 2 h 38 min for the canonical network, 5 h 15 min for the AS-aware network and 5 min 33 s for postprocessing. [Network timings](AlterNetCode/results/DCM/DCM_runtime.yaml) · [Postprocessing timing](AlterNetCode/results/DCM/DCM_runtime_postprocessing.yaml)
- I copied all **11 output files** from the workstation into `AlterNetCode/results/DCM/` (3.34 GB in total). The two full network tables are `DCM_canonical.tsv` and `DCM_as_aware.tsv`. The same directory holds six filtered edge tables, the filtering counts and the two timing files.

## 4 December 2026 · Adding a download script for the completed DCM results

- I asked ChatGPT to write a script so others can use the results without rerunning the analysis. Running `./download_dcm_results.sh` from the repository root downloads the files from my Google Drive and verifies their SHA-256 checksums. [Download script](download_dcm_results.sh)

## 4 December 2026 · Identifying the script for Figure 3E/F

- I identified `R/descriptive_plots.R` as the authors' script for Figure 3E/F and copied it into `figure_reproduction/`. [Local copy](figure_reproduction/descriptive_plots.R) · [Original script at commit `8765f20`](https://github.com/bionetslab/alternet-manuscript/blob/8765f208d737944986ff76fd911afb8a72df3fad/R/descriptive_plots.R)
- Figure 3E/F uses the DCM cohort, and we ran AlterNet only on DCM samples for our reproduction. I therefore set `conditions` to `c('DCM')` in the local script.

Our completed AlterNet run produced three of the six DCM inputs. They are in `AlterNetCode/results/DCM/`.

- `DCM_unique_isoforms.tsv`
- `DCM_likely_isoform_specific.tsv`
- `DCM_as_aware.tsv`

We still need to generate three files to run the full plotting script.

- `DCM_as_aware_annotated.tsv`
- `transcript_mapper.tsv`
- `DCM_isoform_categories.tsv`

We may only need some of these files for Figure 3E/F. We'll generate all three anyway, since running the full script could give us a few extra plots for free.

## 4 December 2026 · Preparing the three missing DCM plot inputs

- I found the Python cells that generate all three files in the authors' AlterNet tutorial notebook. We'll now use those cells with our own DCM data and file paths. [Tutorial notebook](AlterNetCode/src/alternet/tutorials/alternet_tutorial.ipynb)

## 5 December 2026 · Generating the three DCM plot inputs

- The original notebook is unusable as a complete workflow in its published form.
- ChatGPT created `figure_reproduction/prepare_dcm_plot_inputs.py`. The script follows the DCM workflow in cells 7–9 of the authors' notebook directly, with the file paths adjusted to our project. [Preparation script](figure_reproduction/prepare_dcm_plot_inputs.py) · [Notebook](AlterNetCode/src/alternet/tutorials/alternet_tutorial.ipynb)
- With the DCM results and inputs in place, I can generate all three files in `AlterNetCode/results/DCM/` by running this command from the repository root.

  ```bash
  (cd AlterNetCode && pixi run python ../figure_reproduction/prepare_dcm_plot_inputs.py)
  ```

- We ran the script on our DCM data. The three output files are in `AlterNetCode/results/DCM/`. [README instructions](README.md#prepare-the-dcm-inputs-for-figure-3)

## 5 December 2026 · Running the Figure 3 plots with Pixi

- We set up a separate R environment in `figure_reproduction/`. Its lockfile pins R 4.4.3 and the plotting packages for Ubuntu x86_64. Pixi installs the environment in the user cache so that R can start even when the repository path contains spaces. [Pixi manifest](figure_reproduction/pixi.toml) · [Lockfile](figure_reproduction/pixi.lock)
- We changed the six input paths in `descriptive_plots.R` to read from `AlterNetCode/results/DCM/` and set the output path to `figure_reproduction/DCMdescriptive_isoform.pdf`. These were the only edits to the R script in this step. [Plot script](figure_reproduction/descriptive_plots.R)
- From the repository root, `(cd figure_reproduction && pixi run plot)` generates one PDF page with panels A–F. The empirical p-values in E/F can vary because the authors' script samples without setting a seed. [README instructions](README.md#plot-figure-3-for-dcm)
- We ran the plot with all six DCM files on Ubuntu 24.04.5 LTS (x86_64) using Pixi 0.86.0. The run produced `figure_reproduction/DCMdescriptive_isoform.pdf` with all six panels.

## 6 December 2026 · Comparing the DCM results with Figure 3

- The paper's red lines correspond to 55 non-principal TF isoforms with a unique Pfam domain (E) and 422 with a missing domain (F). We counted 22 and 71. The paper reports *p* = 0.001 for both panels. Our saved figure shows 0.986 and 0.787. For panels A–D, all four selected comparisons agreed in direction. The largest difference was in B, where 58% of our isoform-specific edges had a source with a unique exon, compared with 91% in the paper. [Published Figure 3](Paper.pdf#page=5) · [Our figure](figure_reproduction/DCMdescriptive_isoform.pdf) · [Results table](README.md#reproduction-results)
- We ran the full plotting script five times on the same saved network, setting the R seed to 1 through 5 in separate R sessions. Each run drew 1,000 subnetworks. The *p*-values ranged from 0.980 to 0.988 for E and from 0.764 to 0.776 for F. Our DCM network showed no evidence for the reported enrichment. Its entire sampling pool contained only 151 distinct non-principal isoforms with a missing domain, while a typical published draw contained about 280.
- Each draw sampled 2,116 edges with non-principal sources from the filtered AS-aware network and counted each sampled source transcript once. We kept the authors' R formula, `(b+1)/1000`, where `b` counts draws at least as large as the observation. Using the paper's denominator of 1,001 gives the same conclusion. [Plot script](figure_reproduction/descriptive_plots.R)

With Pixi installed and the six DCM input files prepared, run the following command from the repository root.

```bash
./figure_reproduction/repeat_dcm_plots.sh
```

The script prints the temporary output directory and the E/F p-values for each seed. The five sets of PDFs are in subdirectories `1/` through `5/` of that directory. [Repeat script](figure_reproduction/repeat_dcm_plots.sh)

## 14 December 2026 · Preparing a second DCM run at 70% expression prevalence

- As usual, I gave ChatGPT precise instructions on what to do. ChatGPT carried out all the work described in this entry, including writing the scripts and documentation.
- To check how much the 90% cutoff affects Figure 3, we prepared a second analysis of the same 166 samples. We used the [Step 3 filter](Steps/Step3_CreatingTheMatrix/ReadMeFilteringandNormalization.md#70-expression-filter) on the original 670,670-row matrix with `--min-positive-fraction 0.7` and a separate output directory, `files/matrix/filtered_70/`. We kept the APPRIS 116 `protein_coding` criterion, annotations, TPM values, standardization and ten repetitions per network unchanged.
- **TPM > 0 in at least 117 samples** retained **46,974 transcripts from 14,036 genes**. The number of TF isoforms rose from 2,409 to 4,786. An independent count found 649 coding transcripts with exactly 117 positive values and 651 with 116. Selecting the rows with at least 150 positives reproduced the original 90% matrix byte for byte.
- We uploaded the [70% matrix](https://drive.google.com/file/d/1FKsaAr1gJuZsPtZKj99Uqe_HzIkWoCSH/view?usp=drivesdk) to Google Drive and verified all five downloads in an empty directory without signing in. The new TSV is 67,023,523 bytes. [Data and SHA-256 checksums](data.md#download-checksums)
- From the repository root, `./run_dcm_70.sh` starts setup, inference, plot preparation and Figure 3 in tmux session `alternet70`. It keeps the network tables, both PDFs and `run.log` in `AlterNetCode/results/DCM_70/`. The original commands still select 90%. [Run instructions](README.md#run-dcm-with-the-70-expression-filter) · [Launch script](run_dcm_70.sh)
- The first 70% launch on `bs201` stopped during installation of the R environment when the root partition ran out of space. Both DCM workflows now use [a shared startup script](dcm_env.sh) to keep the Pixi cache, R environment and temporary files under `files/runtime/` in the clone on `/loctmp`. The analysis is unchanged.

## 15 December 2026 · Figure 3 with the 70% expression filter

- I ran `./run_dcm_70.sh` on `bs201` with all 166 DCM samples and ten repetitions per network. The run started on 14 December at 21:03:20 and finished on 15 December at 12:12:15 (Berlin time, exit code 0). The full workflow took **15 h 08 min 55 s**. AlterNet recorded 3 h 39 min 05 s for the canonical network, 11 h 14 min 35 s for the AS-aware network and 9 min 51 s for postprocessing.
- I copied the 17 output files (6.47 GB) into `AlterNetCode/results/DCM_70/`, which Git ignores. Following my instructions, ChatGPT copied the [original 70% PDF](figure_reproduction/DCMdescriptive_isoform_70.pdf) unchanged into `figure_reproduction/`, rendered the [PNG preview](figure_reproduction/DCMdescriptive_isoform_70.png) and documented the [comparison in the README](README.md#70-expression-filter).
- In the **70% run**, 1,200 distinct non-principal TF isoforms accounted for 3,868 edges in the isoform-specific network. In panel E, we counted **42** isoforms with a unique Pfam domain (*p* = 0.049), compared with **55** in [the paper](Paper.pdf#page=5). In panel F, we counted **183** isoforms with a missing Pfam domain (*p* = 0.001), compared with **422** in the paper.
- ChatGPT reran the [plot script](figure_reproduction/descriptive_plots.R) locally in five separate R 4.4.3 sessions using the saved 70% network. Each session sampled 1,000 random subnetworks. In seed order (1–5), panel E gave *p* = **0.042, 0.055, 0.055, 0.056, 0.049**. Panel F gave *p* = **0.001** every time. Only the sampling varied across these repeats. To repeat this check after the 70% run, use `./figure_reproduction/repeat_dcm_plots.sh --dcm70` from the repository root.

## 25 December 2026 · Starting the seminar extension

- As proposed in my [seminar presentation](Presentation/2026-12-16/AlterNet.tex#L320-L334), I want to build my own “DIGGER” file for AlterNet using exon and Pfam IDs from **Ensembl 116 BioMart**. I want to find out how much the choice of annotation affects TF isoform coverage and the results for Figure 3E/F.
- In [Step 5](Steps/Step5_Extension/README.md), I will reuse the BioMart export from [Step 4](Steps/Step4_DownloadingCreatingOwnDIGGER/README.md). I want to understand how AlterNet handles missing Pfam annotations and how that affects the counts in Figure 3F.

## 25 December 2026 · Reusing the networks for a different DIGGER file

- I checked where AlterNet saves the networks. The [runner](AlterNetCode/src/alternet/runners/run_alternet.py#L82-L103) writes `DCM_canonical.tsv` and `DCM_as_aware.tsv` before postprocessing. ChatGPT verified the row counts of all four saved networks against the filtering logs for the 90% and 70% runs. Since DIGGER only supplies annotations, I can reuse the same inferred edges and importance scores when I change the annotation file.

## 25 December 2026 · Preparing the 50% DCM run with the original DIGGER file

- For the expression cutoff in Section 4.2 of the paper, I asked ChatGPT to prepare a new run with the original DIGGER file. The [Step 3 filter](Steps/Step3_CreatingTheMatrix/ReadMeFilteringandNormalization.md#50-expression-filter) kept APPRIS 116 `protein_coding` transcripts with TPM > 0 in at least **83 of 166 samples**. This retained **71,320 transcripts from 15,278 genes**, including **7,266 TF isoforms**. The stricter 70% and 90% subsets matched our previous matrices byte for byte.
- With my approval, ChatGPT uploaded the [compressed 50% matrix](https://drive.google.com/file/d/1V5biXPoTCoQSiiiuzJnXUIkuBMCgwlQX/view?usp=drivesdk) to the shared project folder. ChatGPT downloaded all five inputs into an empty test directory without signing in and verified their [SHA-256 checksums](data.md#download-checksums).
- [`./run_dcm_50.sh`](run_dcm_50.sh) launches setup, ten repetitions per network, postprocessing and Figure 3 in tmux session `alternet50`. The output directory is `AlterNetCode/results/DCM_50/`. [Run instructions](README.md#run-dcm-with-the-50-expression-filter)

## 26 December 2026 · Interrupted 50% DCM run and postprocessing recovery

- The 50% run on `bs201` stopped during postprocessing at 14:29 Berlin time (`SIGKILL`, exit code 137). AlterNet had completed all ten repetitions per network. It [saved the canonical network](AlterNetCode/src/alternet/runners/run_alternet.py#L82-L103) the previous evening and the AS-aware network and `DCM_runtime.yaml` at 14:19. I suspected that the process ran out of RAM, but I could not access the system logs to confirm this.
- I asked ChatGPT to add `./run_dcm_50.sh --resume` so I can reuse both networks and continue through Figure 3 in tmux. To reduce peak RAM use, the [recovery script](AlterNetCode/resume_dcm.py) processes the networks in 32 batches by target gene. It keeps all isoforms of each gene–target pair together and computes a single 80th percentile across all batches. For Figure 3, Python now filters the AS-aware network in chunks and R reads only the two columns it needs from that file.
- ChatGPT checked the new workflow against the completed 70% run. All filter counts and the contents of all six edge tables matched the original results after accounting for row order, indices and the order of annotation IDs.

## 26 December 2026 · Figure 3 with the 50% expression filter

- I ran `./run_dcm_50.sh --resume` on `bs201`. Postprocessing and plotting finished in **7 min 59 s** (exit code 0). Reusing both networks saved **20 h 24 min 55 s** of inference. I copied the results into `AlterNetCode/results/DCM_50/`. ChatGPT added the unchanged [50% PDF](figure_reproduction/DCMdescriptive_isoform_50.pdf) and a [PNG preview](figure_reproduction/DCMdescriptive_isoform_50.png) to the [README comparison](README.md#figure-3ef-comparison).

| Expression filter | Edges from non-principal TFs | Distinct non-principal TF isoforms | E · Unique domain (*p*) | F · Missing domain (*p*) |
| --- | ---: | ---: | ---: | ---: |
| 90% | 2,116 | 573 | 22 (0.986) | 71 (0.787) |
| 70% | 3,868 | 1,200 | 42 (0.049) | 183 (0.001) |
| 50% | 3,959 | 1,514 | 55 (0.001) | 230 (0.001) |
| Paper | — | — | 55 (0.001) | 422 (0.001) |

- **Figure 3E.** The 50% run matched the published count and *p*-value. ChatGPT checked the principal isoforms of the same gene in each run's `transcript_mapper.tsv`. They had no recorded Pfam domain for 17 of 22 hits at 90%, 31 of 42 at 70% and **39 of 55 at 50%**. [AlterNet's set difference](AlterNetCode/src/alternet/annotation.py#L133-L142) then classifies every Pfam domain recorded for the non-principal isoform as unique. Biological uniqueness remains uncertain in these cases.
- **Figure 3F.** The 50% count remained **192 below the paper** (45.5% fewer), despite the same *p*-value. The proportion of non-principal TF isoforms with a missing domain barely changed between 70% (15.25%) and 50% (15.19%). At 50%, 861 of the 1,514 isoforms had no Pfam list of their own even though their principal counterparts had Pfam hits. [AlterNet returns an empty list of missing domains](AlterNetCode/src/alternet/annotation.py#L167-L175) for these cases. We cannot infer domain loss from a missing annotation.
- **Sampling check.** ChatGPT reran the plot script on the saved 50% network in five separate R sessions (seeds 1–5). Each session drew 1,000 subnetworks of 3,959 edges from the 117,470 eligible AS-aware edges. The random draws averaged about 40 isoforms in E and 146 in F. None reached the observed counts, so **both panels gave *p* = 0.001 in all five repeats**. This checks sampling variability on one inferred network. To repeat the check, run `./figure_reproduction/repeat_dcm_plots.sh --dcm50`.

## 26 December 2026 · Next steps for the extension

- First, I will use our [Ensembl 116 BioMart table from Step 4](Steps/Step4_DownloadingCreatingOwnDIGGER/README.md) in place of AlterNet's bundled DIGGER file and compare the results for Figure 3E/F on the same saved networks.
- Then I will check how much the counts and empirical *p*-values change when I treat an isoform's domain status as **unknown** if it has no recorded Pfam hit or is absent from DIGGER. The bundled file covers only chromosomes **1–22, X and Y**. A transcript can therefore be missing simply because of its genomic location. Its absence from the file is no evidence that the isoform lacks a domain.
