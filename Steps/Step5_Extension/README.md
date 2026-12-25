# Step 5 · Building an Ensembl 116 alternative to DIGGER

How much does the choice of exon and Pfam annotations affect **Figure 3E/F**? For the seminar extension, I want to build an annotation file for AlterNet using Ensembl 116, the same release I used for the transcript reference, gene mapping and APPRIS.

Both completed DCM runs used AlterNet's original `digger_data.csv`. At the 70% expression cutoff, that file supplied Pfam IDs for only **2,006 of 4,786 TF isoforms**. [Coverage in the seminar presentation](../../Presentation/2026-12-16/AlterNet.tex#L274-L294)

## What I can reuse from Step 4

[Step 4](../Step4_DownloadingCreatingOwnDIGGER/README.md) produced a verified BioMart export for **382,428 transcripts**. The [download script](../Step4_DownloadingCreatingOwnDIGGER/download_ensembl_mart.py) and [reconstruction script](../Step4_DownloadingCreatingOwnDIGGER/create_biomart_exons_pfam.py) are my starting points. The source tables and export are stored locally under `files/special_files/`.

## Missing Pfam annotations

I want to look into how AlterNet handles missing Pfam annotations.

## Planned comparison

I will compare both annotations on the same DCM network at each expression cutoff proposed in the [seminar presentation](../../Presentation/2026-12-16/AlterNet.tex#L320-L334). The **70%** network is already available. The **50%** and **60%** networks would require new runs.

For each cutoff, I want to compare Pfam coverage, the number of non-principal TF isoforms with unique (E) or missing (F) domains, and the empirical *p*-values for both panels.
