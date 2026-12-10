# 02_compile_dryspec_dataset.R
# Clean the jump-corrected spectra and write the final published files.
#   - remove measurements replaced by later remeasurements
#   - correct mislabeled sample names
#   - join per-sample notes from external compiled dataset
#   - join QC flags from enspec_qc output
#
# Input:  out_dir/01_dryspec_metadata.csv, out_dir/01_dryspec_jump_corrected.csv
#         data/corrections/remeasured_samples.csv, data/corrections/samples_to_rename.csv
#         notes_file  (set in config.R, path to external compiled dataset)
#         qc_flags_dir (set in config.R, folder of enspec_qc *_flag.csv files)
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

## 4a. Correct SampleID for digit-encoded subsamples ----
# For sample 1621, two alternative 4-digit codes were used to record subsample
# identity in the SampleID position of the filename: 9621 and 6621. These are
# not real SampleIDs — the correct SampleID is 1621. DryspecName and DryspecID
# are preserved as-is to maintain links to chemistry and other datasets.
digit_subsample_fix <- data.frame(
  parsed_SampleID = as.integer(c(9621, 6621)),
  correct_SampleID = as.integer(1621)
)

fix_rows <- df$SampleID %in% digit_subsample_fix$parsed_SampleID
if (any(fix_rows)) {
  df$SampleID[fix_rows] <- digit_subsample_fix$correct_SampleID[
    match(df$SampleID[fix_rows], digit_subsample_fix$parsed_SampleID)
  ]
  message(sprintf("SampleID corrected for %d rows (9621/6621 -> 1621).", sum(fix_rows)))
} else {
  warning("digit_subsample_fix: no rows matched 9621 or 6621 — check if parse changed.")
}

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

## 6. Build output data frames ----
spectra_out <- df |>
  select(DryspecName = sample_name, DryspecID = dryspecID, SampleID, SubsampleID,
         FreshjoinID, Microwaved, Replicate = replicate, matches("^X\\d+$"))

metadata_out <- df |>
  select(DryspecName = sample_name, DryspecID = dryspecID, Raw_File_Name, Session,
         Operator, Measurement_Date, Measurement_Time, WhiteRef_DateTime,
         Program_Version, Instrument_Serial_Number)

## 6a. Join per-sample notes ----
# notes_file (set in config.R) is an external CSV with columns:
#   sampleID       - dryspecID format with "avuelo_" prefix, e.g. "avuelo_1646_n"
#   notes_dry_spec - free-text notes; only notes mentioning "well" are joined
# Join is many-to-one: all replicates of a dryspecID receive the same note.

if (!file.exists(notes_file))
  stop("notes_file not found: ", notes_file)

notes_raw <- read.csv(notes_file, stringsAsFactors = FALSE)

missing_cols <- setdiff(c("sampleID", "notes_dry_spec"), names(notes_raw))
if (length(missing_cols) > 0)
  stop("notes_file missing expected column(s): ", paste(missing_cols, collapse = ", "))

dupes <- notes_raw$sampleID[duplicated(notes_raw$sampleID)]
if (length(dupes) > 0)
  message(sprintf("Notes file has %d duplicate sampleID(s) — first row used: %s",
                  length(dupes), paste(unique(dupes), collapse = ", ")))

notes_lookup <- notes_raw |>
  select(DryspecID = sampleID, Notes = notes_dry_spec) |>
  mutate(DryspecID = sub("^avuelo_", "", DryspecID)) |>  # match metadata_out format
  filter(grepl("well", Notes, ignore.case = TRUE)) |>    # well-specific notes only
  distinct(DryspecID, .keep_all = TRUE)

metadata_out <- left_join(metadata_out, notes_lookup, by = "DryspecID")
message(sprintf("Notes joined: %d of %d rows have a note.",
                sum(!is.na(metadata_out$Notes) & metadata_out$Notes != ""),
                nrow(metadata_out)))

## 6b. Join QC flags ----
# qc_flags_dir (set in config.R) is a folder of enspec_qc output files named
# "<check>_flags.csv", each containing a DryspecName column of measurements
# that failed that check. The check name is derived from the filename by
# stripping "_flags.csv". Multiple flags per measurement are collapsed into a
# semicolon-separated string in QC_Flag; unflagged measurements get NA.

if (!dir.exists(qc_flags_dir))
  stop("qc_flags_dir not found: ", qc_flags_dir)

flag_files <- list.files(qc_flags_dir, pattern = "_flags\\.csv$", full.names = TRUE)
if (length(flag_files) == 0)
  stop("qc_flags_dir contains no *_flags.csv files: ", qc_flags_dir)

# Read all flag files; skip those with a header but no data rows (clean check)
check_names <- sub("_flags\\.csv$", "", basename(flag_files))
flag_list_raw <- setNames(
  lapply(flag_files, function(f) {
    d <- tryCatch(read.csv(f, stringsAsFactors = FALSE),
                  error = function(e) NULL)   # catches empty files (no header)
    if (is.null(d) || nrow(d) == 0) return(NULL)  # NULL or header-only: clean check
    name_col <- if ("DryspecName" %in% names(d)) "DryspecName" else names(d)[1]
    unique(d[[name_col]])
  }),
  check_names
)

# Keep only checks that flagged at least one measurement
flag_list <- Filter(Negate(is.null), flag_list_raw)
message(sprintf("%d of %d QC checks raised flags: %s",
                length(flag_list), length(flag_list_raw),
                if (length(flag_list) > 0) paste(names(flag_list), collapse = ", ")
                else "none"))
message(sprintf("QC checks found (%d): %s", length(check_names),
                paste(check_names, collapse = ", ")))

metadata_out$QC_Flag <- sapply(metadata_out$DryspecName, function(nm) {
  failed <- names(flag_list)[vapply(flag_list, `%in%`, logical(1), x = nm)]
  if (length(failed) == 0) NA_character_ else paste(failed, collapse = ";")
}, USE.NAMES = FALSE)

message(sprintf("Measurements with at least one QC flag: %d of %d (%.1f%%)",
                sum(!is.na(metadata_out$QC_Flag)),
                nrow(metadata_out),
                100 * mean(!is.na(metadata_out$QC_Flag))))

## 7. Write final files ----
write.csv(spectra_out,  file.path(final_dir, "ovendry_spectra.csv"),  row.names = FALSE)
write.csv(metadata_out, file.path(final_dir, "ovendry_metadata.csv"), row.names = FALSE)

## 8. Check written files ----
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
