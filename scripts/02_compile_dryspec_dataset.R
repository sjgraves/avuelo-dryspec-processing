# 02_compile_dryspec_dataset.R
# Clean the jump-corrected spectra and write the final published files.
#   - remove measurements replaced by later remeasurements
#   - correct mislabeled sample names
#
# Input:  out_dir/01_dryspec_metadata.csv, out_dir/01_dryspec_jump_corrected.csv
#         data/corrections/remeasured_samples.csv, data/corrections/samples_to_rename.csv
# Output: out_dir/final/ovendry_spectra.csv, out_dir/final/ovendry_metadata.csv
#         out_dir/checks/02_processing_summary.csv, out_dir/checks/02_excluded_names.csv

## 0. Setup ----
library(dplyr)

source("config.R")
source("R/parse_sample_names.R")
final_dir <- file.path(out_dir, "final")
check_dir <- file.path(out_dir, "checks")
dir.create(final_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(check_dir, showWarnings = FALSE, recursive = TRUE)

## 1. Read data ----
metadata   <- read.csv(file.path(out_dir, "01_dryspec_metadata.csv"))
spectra    <- read.csv(file.path(out_dir, "01_dryspec_jump_corrected.csv"))
remeasured <- read.csv("data/corrections/remeasured_samples.csv")
renames    <- read.csv("data/corrections/samples_to_rename.csv")

## 2. Join metadata and spectra (one row per raw file) ----
df <- inner_join(metadata, spectra,
                 by = c("sample_name", "Session"),
                 relationship = "one-to-one", unmatched = "error")
row_counts <- c(raw_files = nrow(df))

## 2a. Remove files that are not part of this dataset ----
# Names that are not sample names (e.g. test files), and treatments other than
# microwaved (no code) or not microwaved ("nm"). Review this list before publishing.
keep_treatments <- c(NA, "nm")

valid <- is_valid_dryspec_name(df$sample_name)
code  <- dryspec_treatment_code(df$sample_name)
drop  <- !valid | !code %in% keep_treatments

excluded <- data.frame(
  sample_name = df$sample_name[drop],
  Session     = df$Session[drop],
  reason      = ifelse(!valid[drop], "name does not match sample pattern",
                       paste("excluded treatment:", code[drop]))
)
table(excluded$reason)
write.csv(excluded, file.path(check_dir, "02_excluded_names.csv"), row.names = FALSE)

df <- parse_dryspec_name(df[!drop, ])
row_counts["after_exclusions"] <- nrow(df)

## 3. Remove superseded remeasurements ----
# combine_remove = "<dryspecID>/<Session>" of measurements replaced by a remeasurement
key <- paste(df$dryspecID, df$Session, sep = "/")

# Table entries that match nothing: likely a typo or stale entry
setdiff(remeasured$combine_remove, key)  # expect character(0)

removed <- df[key %in% remeasured$combine_remove, c("sample_name", "Session")]
removed                                   # rows being dropped
df <- df[!key %in% remeasured$combine_remove, ]
row_counts["after_remeasure_removal"] <- nrow(df)

## 4. Correct mislabeled samples ----
setdiff(renames$original_dryspecID, df$dryspecID)  # expect character(0)

df$Raw_File_Name <- df$sample_name
hit <- match(df$dryspecID, renames$original_dryspecID)
fix <- !is.na(hit)
df$sample_name[fix] <- paste0("avuelo_", renames$updated_dryspecID[hit[fix]], "_", df$replicate[fix])
df <- parse_dryspec_name(df)

df[fix, c("Raw_File_Name", "sample_name")]  # every rename, before -> after
stopifnot(all(df$dryspecID[fix] == renames$updated_dryspecID[hit[fix]]))
row_counts["after_renaming"] <- nrow(df)    # should equal previous step

## 5. Checks ----
stopifnot(!anyDuplicated(df$sample_name))   # each published name is unique

row_counts
table(Microwaved = df$Microwaved)
length(unique(df$dryspecID))
length(unique(df$SampleID))

# Replicates per dryspecID: list any that are unusually low or high
reps <- table(df$dryspecID)
table(reps)
names(reps)[reps < 3]

# Spectral values
refl <- as.matrix(select(df, matches("^X\\d+$")))
ncol(refl)                                  # expect 2151 (350-2500 nm)
sum(is.na(refl))                            # expect 0
range(refl)
sum(apply(refl, 1, function(r) any(r < 0 | r > 1)))  # spectra outside 0-1

## 6. Write final files ----
spectra_out <- df |>
  select(DryspecName = sample_name, DryspecID = dryspecID, SampleID, SubsampleID,
         FreshjoinID, Microwaved, Replicate = replicate, matches("^X\\d+$"))

metadata_out <- df |>
  select(DryspecName = sample_name, Raw_File_Name, Session, Operator,
         Measurement_Date, Measurement_Time, WhiteRef_DateTime,
         Program_Version, Instrument_Serial_Number)

write.csv(spectra_out,  file.path(final_dir, "ovendry_spectra.csv"),  row.names = FALSE)
write.csv(metadata_out, file.path(final_dir, "ovendry_metadata.csv"), row.names = FALSE)

## 7. Check written files ----
spectra_check  <- read.csv(file.path(final_dir, "ovendry_spectra.csv"),
                           colClasses = c(Replicate = "character"))
metadata_check <- read.csv(file.path(final_dir, "ovendry_metadata.csv"))
stopifnot(identical(dim(spectra_check), dim(spectra_out)),
          identical(spectra_check$DryspecName, metadata_check$DryspecName),
          isTRUE(all.equal(as.matrix(select(spectra_check, matches("^X\\d+$"))), refl,
                           check.attributes = FALSE)))

summary_tbl <- data.frame(
  check = c(names(row_counts), "renamed", "microwaved", "not_microwaved", "unique_dryspecID"),
  n     = c(row_counts, sum(fix), sum(df$Microwaved), sum(!df$Microwaved), length(reps))
)
summary_tbl
write.csv(summary_tbl, file.path(check_dir, "02_processing_summary.csv"), row.names = FALSE)
