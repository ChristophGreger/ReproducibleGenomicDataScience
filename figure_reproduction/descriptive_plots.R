library(ggplot2)
library(data.table)
library(stringr)
library(scales)

library(patchwork)
require(tidyverse)

base_theme<-theme_bw()+theme(
  panel.grid.major = element_blank(),
  panel.grid.minor = element_blank(),
  axis.line = element_blank(),
  panel.border = element_rect(color = "black", fill = NA, linewidth = 0.8),
  text = element_text(size = 8, family = "sans"),
  axis.text.x = element_text(angle = 0, hjust = 0.5),
  axis.title.y = element_text(
    # Reduce margin (padding) using unit(top, right, bottom, left, "unit")
    # Example: Reduce space ABOVE the label (top margin) to 2 points
    margin = margin(t = -3, r = 0, b = -3, l = 0, unit = "pt")
  ))




results_dir <- "../AlterNetCode/results/DCM"
run_flags <- intersect(commandArgs(trailingOnly = TRUE), c("--dcm50", "--dcm70"))
if (length(run_flags) > 1) stop("Choose only one expression cutoff.")
if (length(run_flags) == 1) {
  # Keep both the explicit ggsave output and the default Rplots.pdf with this run.
  setwd(paste0(results_dir, "_", sub("^--dcm", "", run_flags)))
  results_dir <- "."
}

conditions <- c('DCM')
for (condi in conditions){
    
  transcript_mapper<-fread(file.path(results_dir, 'transcript_mapper.tsv'))
  
  #Read file and make colnames
  dcm.unique<-fread(file.path(results_dir, paste0(condi, '_unique_isoforms.tsv')))
  colnames(dcm.unique) <- sapply(colnames(dcm.unique), function(x) str_replace_all(x, ' ', '_'))
  
  names(dcm.unique)[names(dcm.unique) == 'median_importance'] <- 'median_importance_te'
  
  dcm.likely.u<-fread(file.path(results_dir, paste0(condi, '_likely_isoform_specific.tsv')))
  colnames(dcm.likely.u) <- sapply(colnames(dcm.likely.u), function(x) str_replace_all(x, ' ', '_'))
  
  cols <-c('source_transcript', 'source_gene', 'target_gene', "Exon_stable_ID","Pfam_ID", 'median_importance_te', 
           'APPRIS_Annotation', 'Trifid_Score',
           "unique_Exon_stable_ID","unique_Pfam_ID","missing_Exon_stable_ID","missing_Pfam_ID",
           "source_transcript_name" ,"source_gene_name","target_gene_name" )
  
  #Concatenate files
  dcm.likely.u<-dcm.likely.u[, cols, with=FALSE]
  dcm.unique<-dcm.unique[, cols, with=FALSE]
  dcm.unique<-rbind(dcm.unique, dcm.likely.u)
  #dcm.unique <- dcm.unique[!duplicated(dcm.unique$source_transcript)]
  
  #Compute cutoff
  cutoff<-min(dcm.unique$median_importance_te)
  dcm.asaware<- fread(file.path(results_dir, paste0(condi,'_as_aware.tsv')),
                      select = c("source", "median_importance"))
  colnames(dcm.asaware) <- sapply(colnames(dcm.asaware), function(x) str_replace_all(x, ' ', '_'))
  
  dcm.asaware<- dcm.asaware[median_importance>=cutoff]
  #dcm.asaware <- dcm.asaware[!duplicated(dcm.asaware$source)]
  
  dcm.asaware<-merge(dcm.asaware, transcript_mapper, by.x = 'source', by.y = 'Transcript stable ID')
  colnames(dcm.asaware) <- sapply(colnames(dcm.asaware), function(x) str_replace_all(x, ' ', '_'))
  
  pattern <- "PF\\d+"
  dcm.unique <- dcm.unique %>%
    mutate(unique_Pfam_ID = map(unique_Pfam_ID, ~ as.vector(str_extract_all(.x, pattern, simplify = TRUE))))
  
  pattern <- "PF\\d+"
  dcm.unique <- dcm.unique %>%
    mutate(missing_Pfam_ID = map(missing_Pfam_ID, ~ as.vector(str_extract_all(.x, pattern, simplify = TRUE))))
  
  pattern <- "ENSE\\d+"
  dcm.unique <- dcm.unique %>%
    mutate(unique_Exon_stable_ID = map(unique_Exon_stable_ID, ~ as.vector(str_extract_all(.x, pattern, simplify = TRUE))))
  
  dcm.unique$has_unique_pfam <- sapply(dcm.unique$unique_Pfam_ID, function(x) length(x)>0)
  dcm.unique$has_missing_pfam <- sapply(dcm.unique$missing_Pfam_ID, function(x) length(x)>0)
  dcm.unique$has_unique_exons <- sapply(dcm.unique$unique_Exon_stable_ID, function(x) length(x)>0)
  
  dcm.unique$type<-'filtered isoform-\nspecific subnetwork'
  dcm.asaware$type<-'filtered AS-aware\nnetwork'
  
  custom_colors <- c(
    'filtered isoform-\nspecific subnetwork' = "#ff2c00", 
    "filtered AS-aware\nnetwork" = "grey"
  )
  
  appris_annot<-rbind(dcm.unique[, .(source_transcript, APPRIS_Annotation, Trifid_Score, type)], dcm.asaware[, .(source, APPRIS_Annotation,Trifid_Score, type)], use.names=FALSE)
  appris_annot_count<-merge(appris_annot[, .N, by=c('APPRIS_Annotation', 'type')], appris_annot[, .N, by=c('type')], by = 'type')
  appris_annot_count$percentage<-appris_annot_count$N.x/appris_annot_count$N.y
  appris_annot_count <- appris_annot_count[APPRIS_Annotation!=""]

  appris_annot_count$APPRIS_short<-sapply(appris_annot_count$APPRIS_Annotation, function(x) str_replace(x, ':[0-9M]', ''))
  
  
  p1u <- ggplot(appris_annot_count, aes(x = APPRIS_short, y=percentage, fill = as.factor(type))) +
    geom_bar(stat = 'identity', position = 'dodge') +
    scale_y_continuous(labels = scales::percent) +
    labs(y = "Fraction of isoforms\nin network", x = "APPRIS category") +
    base_theme+
    theme(legend.position = 'None')+
    scale_fill_manual(values = custom_colors) 
  p1u
  
  
  appris_annot$Trifid_Score_rounded<-round(appris_annot$Trifid_Score, 1)
  appris_annot_count_tf<-merge(appris_annot[, .N, by=c('Trifid_Score_rounded', 'type')], appris_annot[, .N, by=c('type')], by = 'type')
  appris_annot_count_tf$percentage<-appris_annot_count_tf$N.x/appris_annot_count_tf$N.y
  appris_annot_count_tf <- appris_annot_count_tf[!is.na(Trifid_Score_rounded)]
  
  
  
  p2u <- ggplot(appris_annot_count_tf, aes(x = as.factor(Trifid_Score_rounded), y=percentage, fill = as.factor(type))) +
    geom_bar(stat = 'identity', position = 'dodge') +
    scale_y_continuous(labels = scales::percent) +
    labs(y = "Fraction of isoforms\nin network", x = "TRIFID Score") +
    base_theme+
    scale_fill_manual(values = custom_colors) +
    guides(
      fill  = guide_legend('', position = "inside")
    ) +
    theme(
      legend.margin = margin(0, 0, 0, 0), # turned off for alignment
      legend.justification.top = "left",
      legend.justification.left = "top",
      legend.justification.bottom = "right",
      legend.justification.inside = c(0.65, 0.95),
      legend.location = "plot",
      plot.title.position = "plot",
    )
  p2u
  
  
  
  
  
  isoform_categories<-fread(file.path(results_dir, paste0(condi,'_isoform_categories.tsv')))
  appris_annot_cat<-merge(appris_annot, isoform_categories, by.x = 'source_transcript', by.y = 'Transcript stable ID')
  appris_annot_cat$percentage<-appris_annot_cat$percentage/100

  trifid_vs_percentage<-ggplot(appris_annot_cat, aes(x = Trifid_Score, y = percentage))+
    facet_wrap(~type)+
    xlab('TRIFID Score')+ ylab('Isoform contribution\nto total expression')+
    scale_y_continuous(labels = scales::percent) +
    geom_point(size=0.5)+
    base_theme
  
  
  
  as.aware.annotated<-fread(file.path(results_dir, paste0(condi,'_as_aware_annotated.tsv')))
  colnames(as.aware.annotated) <- sapply(colnames(as.aware.annotated), function(x) str_replace_all(x, ' ', '_'))
  #as.aware.annotated <- as.aware.annotated[!duplicated(as.aware.annotated$source)]
  
  pattern <- "PF\\d+"
  as.aware.annotated <- as.aware.annotated %>%
    mutate(unique_Pfam_ID = map(unique_Pfam_ID, ~ as.vector(str_extract_all(.x, pattern, simplify = TRUE))))
  
  
  pattern <- "PF\\d+"
  as.aware.annotated <- as.aware.annotated %>%
    mutate(missing_Pfam_ID = map(missing_Pfam_ID, ~ as.vector(str_extract_all(.x, pattern, simplify = TRUE))))
  
  as.aware.annotated$has_unique_pfam <- sapply(as.aware.annotated$unique_Pfam_ID, function(x) length(x)>0)
  as.aware.annotated$has_missing_pfam <- sapply(as.aware.annotated$missing_Pfam_ID, function(x) length(x)>0)
  
  pattern <- "ENSE\\d+"
  as.aware.annotated <- as.aware.annotated %>%
    mutate(unique_Exon_stable_ID = map(unique_Exon_stable_ID, ~ as.vector(str_extract_all(.x, pattern, simplify = TRUE))))
  as.aware.annotated$has_unique_exons <- sapply(as.aware.annotated$unique_Exon_stable_ID, function(x) length(x)>0)
  
  
  as.aware.annotated$type<-'filtered AS-aware\nnetwork'
  
  count_domains<-rbind(dcm.unique[, .(has_unique_pfam, type)], as.aware.annotated[, .(has_unique_pfam, type)], use.names=FALSE)
  count_domains<-merge(count_domains[, .N, by=c('has_unique_pfam', 'type')], count_domains[, .N, by=c('type')], by = 'type')
  count_domains$percentage<-count_domains$N.x/count_domains$N.y
  
  
  p3u <- ggplot(count_domains, aes(x =  has_unique_pfam, y=percentage, fill = as.factor(type))) +
    geom_bar(stat = 'identity', position = 'dodge') +
    scale_y_continuous(labels = scales::percent) +
    ylab("Isoform with unique domain\nin network")+
    xlab("")+
    base_theme+
    scale_fill_manual(values = custom_colors) +
    theme(legend.position = 'None')
  
  
  count_exons<-rbind(dcm.unique[, .(has_unique_exons, type)], as.aware.annotated[, .(has_unique_exons, type)], use.names=FALSE)
  count_exons<-merge(count_exons[, .N, by=c('has_unique_exons', 'type')], count_exons[, .N, by=c('type')], by = 'type')
  count_exons$percentage<-count_exons$N.x/count_exons$N.y
  
  
  p4u <- ggplot(count_exons, aes(x =  has_unique_exons, y=percentage, fill = as.factor(type))) +
    geom_bar(stat = 'identity', position = 'dodge') +
    scale_y_continuous(labels = scales::percent) +
    ylab("Isoform with unique exon\nin network")+
    xlab("")+
    base_theme+
    scale_fill_manual(values = custom_colors) +
    theme(legend.position = 'None')
  
  
  
  
  
  
  
  not_principal<-c( "ALTERNATIVE:1" , "MINOR"    , "ALTERNATIVE:2"  )
  subi1<-dcm.unique[dcm.unique$APPRIS_Annotation %in% not_principal]
  subi1<-subi1[!duplicated(source_transcript)]
  number.unqiue.domains<-sum(subi1$has_unique_pfam)
  number.missing.domains<-sum(subi1$has_missing_pfam)
  
  as.aware.annotated.minor<-as.aware.annotated[APPRIS_Annotation %in% not_principal]
  
  
  
  record_n_unique <-list()
  record_n_missing<-list()
  for (i in 1:1000){
    sub<-as.aware.annotated.minor[sample(nrow(as.aware.annotated.minor), nrow(dcm.unique[APPRIS_Annotation %in% not_principal]), replace = FALSE)]
    sub<-sub[!duplicated(sub$source)]
    s<-sum(sub$has_unique_pfam)
    r<-sum(sub$has_missing_pfam)
    record_n_unique[[i]]<-s
    record_n_missing[[i]]<-r
  }
  
  
  record_n_unique<-unlist(record_n_unique)
  record_n_missing<-unlist(record_n_missing)
  
  emp_pval<-function(v.rand, n.true){
    return((sum(v.rand>=n.true)+1)/length(v.rand))
  }
  
  
  emp.p<-emp_pval(record_n_unique, number.unqiue.domains)
  emp.p<-round(emp.p, 4)
  
  emp.p.missing<-round(emp_pval(record_n_missing, number.missing.domains),4)
  
  max_count <- max(ggplot_build(ggplot(mpg, aes(x = hwy)) + 
                                  geom_histogram(binwidth = 2))$data[[1]]$count)
  
  pud<-ggplot(data.table(record_n_unique = record_n_unique), aes(x = record_n_unique))+
    geom_histogram(fill = "white",color = "darkgrey", bins = 31)+base_theme+
    xlab('Non-principal isoforms\nwith unique domain')+
    ylab('Count')+
    geom_vline(
      xintercept = number.unqiue.domains, # Specify the x-location for the line
      linetype = "dashed",  # Set the line style (e.g., "solid", "dotted", "dashed")
      color = "red",        # Set the line color
      linewidth = 1         # Set the line thickness
    ) +
    annotate(
      "text", 
      x = number.unqiue.domains + 1,        # Position the text slightly to the right of the line
      y = 100 ,    # Position the text high up on the y-axis (e.g., 95% of max count)
      label = paste0('p=',emp.p),      # The text label
      color = "red",           
      size = 2,             # Rotate the text 90 degrees for vertical placement
      hjust = 1                # Anchor the text's right side (for rotated text, this pulls it down)
    ) +
  
    
  ggplot(data.table(record_n_missing = record_n_missing), aes(x = record_n_missing))+
    geom_histogram(fill = "white",color = "darkgrey")+base_theme+
    xlab('Non-principal isoforms\nwith missing domain')+ 
    ylab('Count')+
    geom_vline(
      xintercept = number.missing.domains, # Specify the x-location for the line
      linetype = "dashed",  # Set the line style (e.g., "solid", "dotted", "dashed")
      color = "red",        # Set the line color
      linewidth = 1         # Set the line thickness
    ) +
  annotate(
    "text", 
    x = number.missing.domains + 1,        # Position the text slightly to the right of the line
    y = 250 ,    # Position the text high up on the y-axis (e.g., 95% of max count)
    label = paste0('p=',emp.p.missing, "  "),      # The text label
    color = "red",           
    size = 2,             # Rotate the text 90 degrees for vertical placement
    hjust = 1               # Anchor the text's right side (for rotated text, this pulls it down)
  ) 
  
  layout<-"
  ABCCDD
  ##FFFF"
  
  
  
  
  combined_plot <- ( p3u+p4u + p1u+ p2u +pud) + 
    plot_layout(
      ncol = 4, 
      
      design = layout, # A takes up the whole top row (A A), B and C are below
    ) +  
    plot_annotation(tag_levels = 'A')
  
  print(combined_plot)
  ggsave(combined_plot, file=paste0(condi,'descriptive_isoform.pdf'), width = 20 , height = 12, units='cm')
}
