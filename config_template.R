# Copy this file to config.R and set the path to the raw data.
# config.R is not tracked by git.

raw_dir <- "/path/to/AVUELO/dry_spec"  # folders named <YYYYMMDD>_<Operator> containing .asd files
out_dir <- "data/output"
notes_file   <- "path/to/dryspecnotes"
qc_flags_dir <- "path/to/enspec_qc/avuelo/output/flags"  # or NULL to skip
