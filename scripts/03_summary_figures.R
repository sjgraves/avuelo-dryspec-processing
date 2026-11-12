# 03_summary_figures.R
# Summary figures of the published oven-dried spectra.
# Replicates are averaged first, so each DryspecID contributes one spectrum.
#
# Input:  out_dir/final/ovendry_spectra.csv
# Output: out_dir/figures/ovendry_spectra_summary.png
#         out_dir/figures/ovendry_spectra_summary_by_microwave.png

## 0. Setup ----
source("config.R")
source("R/plot_spectra.R")
fig_dir <- file.path(out_dir, "figures")
dir.create(fig_dir, showWarnings = FALSE, recursive = TRUE)

## 1. Read published spectra ----
spectra <- read.csv(file.path(out_dir, "final", "ovendry_spectra.csv"))
metadata <- read.csv(file.path(out_dir,"final","ovendry_metadata.csv"))

## 2. Average replicates per DryspecID ----
spectra_mean <- average_spectra(spectra, by = "DryspecID", keep = "Microwaved")

nrow(spectra_mean)                     # number of DryspecIDs

## 3. All samples together ----
plot_spectra_summary(spectra_mean, file = file.path(fig_dir, "ovendry_spectra_summary.png"))

## 4. Split by microwave treatment ----
plot_spectra_summary(spectra_mean, group = "Microwaved",
                     file = file.path(fig_dir, "ovendry_spectra_summary_by_microwave.png"))

plot_spectra_summary(merge(spectra, metadata[c("DryspecName", "Instrument_Serial_Number")]),
                     group = "Instrument_Serial_Number")
