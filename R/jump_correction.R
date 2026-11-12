# Jump (splice) correction for ASD FieldSpec spectra.
#
# ASD instruments have three detectors: VNIR (350-1000 nm), SWIR1 (1001-1800 nm)
# and SWIR2 (1801-2500 nm). Small offsets between detectors create "jumps" in the
# spectrum at the splice wavelengths. This correction keeps SWIR1 fixed and shifts
# VNIR and SWIR2 so their edges meet the SWIR1 edges.
#
# Adapted from SpectralPredictR (https://github.com/krkovach/SpectralPredictR),
# accessed 2025-09-25, which follows the SpecDAL jump correction.

#' @param spec    Numeric matrix or data frame: rows = spectra, columns = wavelengths.
#'                Column names must be the wavelengths in nm (e.g. "350", "351").
#' @param splices Last wavelength of detector 1 and detector 2.
#' @param method  "additive" (shift by a difference) or "multiplicative" (scale by a ratio).
#' @return        Matrix of corrected spectra, same shape as `spec`.
jump_correct <- function(spec, splices = c(1000, 1800), method = "additive") {
  spec <- as.matrix(spec)
  wl   <- as.numeric(colnames(spec))
  if (anyNA(wl)) stop("Column names of `spec` must be wavelengths.")

  # Detector number for each wavelength: 1 (<= 1000), 2 (<= 1800), 3 (> 1800)
  detector <- findInterval(wl, splices, left.open = TRUE) + 1

  # Edge bands on each side of the two splices
  vnir_end    <- spec[, max(which(detector == 1))]
  swir1_start <- spec[, min(which(detector == 2))]
  swir1_end   <- spec[, max(which(detector == 2))]
  swir2_start <- spec[, min(which(detector == 3))]

  vnir  <- detector == 1
  swir2 <- detector == 3

  if (method == "additive") {
    spec[, vnir]  <- spec[, vnir]  + (swir1_start - vnir_end)
    spec[, swir2] <- spec[, swir2] + (swir1_end - swir2_start)
  } else if (method == "multiplicative") {
    spec[, vnir]  <- spec[, vnir]  * (swir1_start / vnir_end)
    spec[, swir2] <- spec[, swir2] * (swir1_end / swir2_start)
  } else {
    stop("`method` must be 'additive' or 'multiplicative'.")
  }

  spec
}
