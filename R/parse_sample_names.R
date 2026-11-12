# Parse sample information from spectra file names.
#
# Subsample codes: a single letter after the SampleID (e.g. "n", "o").
#   "x" is a spacer used only to hold the place of a missing subsample in
#   non-microwaved names (e.g. "1768_x_nm"); it is not a real subsample.
# "nm" = not microwaved. Names without "nm" are microwaved.
# FreshjoinID = SampleID_subsample, used only to match dry and fresh spectra.
# Samples without a subsample get `subsample_default` in FreshjoinID.

# Dry-spectra name pattern: project _ SampleID _ [subsample _] [treatment _] replicate
dryspec_pattern <- "^[A-Za-z]+_(\\d+)_(?:([A-Za-z])_)?(?:([A-Za-z]+)_)?(\\d+)$"

#' TRUE for names that match the dry-spectra pattern.
is_valid_dryspec_name <- function(x) grepl(dryspec_pattern, x, perl = TRUE)

#' Treatment code in a dry-spectra name, e.g. "nm"; NA if the name has none.
dryspec_treatment_code <- function(x) {
  code <- tolower(stringr::str_match(x, dryspec_pattern)[, 4])
  ifelse(code == "", NA_character_, code)
}

#' Parse dry-spectra names, e.g. "avuelo_1793_n_00000" or "avuelo_1768_x_nm_00005".
#' Adds: SampleID, dryspecID, SubsampleID, FreshjoinID, Microwaved, replicate.
#' Stops with an error if any name does not match the pattern;
#' use is_valid_dryspec_name() to find and remove those first.
parse_dryspec_name <- function(df, col = "sample_name", subsample_default = "O") {
  names_in <- df[[col]]
  m <- stringr::str_match(names_in, dryspec_pattern)

  bad <- is.na(m[, 1])
  if (any(bad)) {
    stop("Names not matching the pattern: ", paste(head(names_in[bad], 10), collapse = ", "))
  }

  sample_id <- as.integer(m[, 2])
  subsample <- toupper(m[, 3])
  has_sub   <- !is.na(subsample) & subsample != "" & subsample != "X"

  treatment <- ifelse(is.na(m[, 4]), "", tolower(m[, 4]))
  if (any(!treatment %in% c("", "nm"))) {
    stop("Unknown treatment codes: ", paste(unique(treatment[!treatment %in% c("", "nm")]), collapse = ", "))
  }

  df$SampleID    <- sample_id
  df$dryspecID   <- sub("^[A-Za-z]+_(.*)_\\d+$", "\\1", names_in)  # name without project and replicate
  df$SubsampleID <- ifelse(has_sub, paste0(sample_id, "_", subsample), as.character(sample_id))
  df$FreshjoinID <- paste(sample_id, ifelse(has_sub, subsample, subsample_default), sep = "_")
  df$Microwaved  <- treatment != "nm"
  df$replicate   <- m[, 5]  # kept as character to preserve zero padding
  df
}

#' Parse fresh-spectra names, e.g. "2494_O_LC_Refl_00001".
#' Adds: SampleID, subsample, FreshjoinID, replicate.
parse_freshspec_name <- function(df, col = "Spectra_Name") {
  # SampleID _ subsample _ [any tokens _] replicate
  pattern <- "^(\\d+)_([A-Za-z])_(?:[^_]+_)*?(\\d+)$"
  names_in <- df[[col]]
  m <- stringr::str_match(names_in, pattern)

  bad <- is.na(m[, 1])
  if (any(bad)) {
    stop("Names not matching the pattern: ", paste(head(names_in[bad], 10), collapse = ", "))
  }

  df$SampleID  <- as.integer(m[, 2])
  df$subsample <- toupper(m[, 3])
  df$FreshjoinID <- paste(df$SampleID, df$subsample, sep = "_")
  df$replicate <- m[, 4]
  df
}
