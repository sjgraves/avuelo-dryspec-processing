# 01_process_dryspec.R
# Read raw ASD dry-leaf spectra, extract file metadata, and apply jump correction.
#
# Input:  raw .asd files in raw_dir, one folder per session named <YYYYMMDD>_<Operator>
# Output: out_dir/01_dryspec_metadata.csv
#         out_dir/01_dryspec_jump_corrected.csv
#         out_dir/checks/01_jump_correction_examples.png
#
# Run from the project root (open the .Rproj file).

## 0. Setup ----
library(spectrolab)  # reads ASD spectra
library(asdreader)   # reads ASD file headers (metadata)

source("config.R")
source("R/jump_correction.R")
check_dir <- file.path(out_dir, "checks")
dir.create(check_dir, showWarnings = FALSE, recursive = TRUE)

## 1. List raw files ----
files <- list.files(raw_dir, pattern = "\\.asd$", recursive = TRUE, full.names = TRUE)
length(files)
table(basename(dirname(files)))  # files per session

## 2. Extract metadata from each file header ----
# when     = time the spectrum was saved (instrument computer clock)
# ref_time = time of the most recent white reference
read_asd_metadata <- function(f) {
  m <- get_metadata(f)
  session <- basename(dirname(f))
  data.frame(
    sample_name              = tools::file_path_sans_ext(basename(f)),
    Session                  = session,
    Operator                 = sub(".*_", "", session),
    Measurement_Date         = format(m$when, "%Y-%m-%d"),
    Measurement_Time         = format(m$when, "%H:%M:%S"),
    WhiteRef_DateTime        = format(m$ref_time, "%Y-%m-%d %H:%M:%S"),
    Program_Version          = m$program_version,
    Instrument_Serial_Number = m$instrument_num
  )
}

metadata <- do.call(rbind, lapply(files, read_asd_metadata))

## 2a. Metadata checks ----
colSums(is.na(metadata))                 # expect all 0
range(as.Date(metadata$Measurement_Date))
table(metadata$Operator)
table(metadata$Instrument_Serial_Number)
table(metadata$Program_Version)

# Minutes from white reference to spectrum: expect small positive values.
# Negative or ~300-360 min suggests a clock or time zone mismatch.
wr_gap <- as.numeric(difftime(
  as.POSIXct(paste(metadata$Measurement_Date, metadata$Measurement_Time)),
  as.POSIXct(metadata$WhiteRef_DateTime), units = "mins"))
summary(wr_gap)
sum(wr_gap < 0)

# Spectra per white reference: expect several, not one shared value for a whole session
summary(as.vector(table(metadata$WhiteRef_DateTime)))

write.csv(metadata, file.path(out_dir, "01_dryspec_metadata.csv"), row.names = FALSE)

## 3. Read spectra ----
spec <- read_spectra(files, format = "asd")

# Check: one spectrum per file, in the same order as `files`
stopifnot(is_spectra(spec),
          identical(names(spec), tools::file_path_sans_ext(basename(files))))

## 4. Jump correction ----
refl <- as.matrix(spec)                 # rows = spectra, columns = wavelengths
colnames(refl) <- bands(spec)
refl_jc <- jump_correct(refl, splices = c(1000, 1800), method = "additive")

## 4a. Jump correction checks ----
jump_size <- function(m) cbind(at_1000 = m[, "1001"] - m[, "1000"],
                               at_1800 = m[, "1801"] - m[, "1800"])

jumps <- jump_size(refl)
summary(jumps)                           # size of jumps before correction

# Largest jumps: check these spectra for instrument or sample problems
big <- order(-pmax(abs(jumps[, 1]), abs(jumps[, 2])))[1:10]
data.frame(sample_name = names(spec)[big], Session = basename(dirname(files))[big], round(jumps[big, ], 4))

# After correction: no jumps, and the SWIR1 detector is unchanged
stopifnot(all(abs(jump_size(refl_jc)) < 1e-10),
          identical(refl[, as.character(1001:1800)], refl_jc[, as.character(1001:1800)]))

# Before/after plot of a few random spectra
set.seed(1)
ex <- sample(nrow(refl), 4)
wl <- as.numeric(colnames(refl))
png(file.path(check_dir, "01_jump_correction_examples.png"), width = 1000, height = 600)
matplot(wl, t(refl[ex, ]), type = "l", lty = 2, col = 1:4,
        xlab = "Wavelength (nm)", ylab = "Reflectance")
matlines(wl, t(refl_jc[ex, ]), lty = 1, col = 1:4)
abline(v = c(1000, 1800), col = "grey60")
legend("topright", c("raw (dashed)", "jump corrected (solid)"), lty = c(2, 1), bty = "n")
dev.off()

## 5. Write corrected spectra ----
spectra_jc <- data.frame(
  sample_name = names(spec),
  Session     = basename(dirname(files)),
  refl_jc,
  check.names = FALSE
)
write.csv(spectra_jc, file.path(out_dir, "01_dryspec_jump_corrected.csv"), row.names = FALSE)
