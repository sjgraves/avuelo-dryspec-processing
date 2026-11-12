#' Average replicate spectra, one row per value of `by`.
#' @param df   Data frame with reflectance columns named X350 ... X2500.
#' @param by   Column identifying the sample (e.g. "DryspecID").
#' @param keep Other columns to carry over; must have one value per sample.
#' @return     Data frame: `by`, `keep` columns, n_replicates, mean reflectance.
average_spectra <- function(df, by = "DryspecID", keep = NULL) {
  spec_cols <- grep("^X\\d+$", names(df), value = TRUE)
  id <- df[[by]]

  # Sum each column by sample, then divide by the number of replicates
  n    <- as.vector(table(id)[unique(id)])
  sums <- rowsum(as.matrix(df[spec_cols]), id, reorder = FALSE)
  means <- sums / n

  info <- unique(df[c(by, keep)])
  if (anyDuplicated(info[[by]])) stop("`keep` columns vary within a sample: ", paste(keep, collapse = ", "))

  out <- data.frame(info[match(rownames(means), info[[by]]), , drop = FALSE],
                    n_replicates = n, means, check.names = FALSE, row.names = NULL)
  out
}

# Summary figure for a set of spectra.
# Left panel: every spectrum. Right panel: mean +/- 1 SD.
# Optionally split by a grouping column (one colour per group).

#' @param df    Data frame with reflectance columns named X350 ... X2500.
#' @param group Optional column name to colour by (e.g. "Microwaved").
#' @param file  Optional .png path. If NULL, draws in the current device.
plot_spectra_summary <- function(df, group = NULL, file = NULL) {
  spec_cols <- grep("^X\\d+$", names(df), value = TRUE)
  wl   <- as.numeric(sub("^X", "", spec_cols))
  refl <- as.matrix(df[spec_cols])

  # Groups and colours
  g <- if (is.null(group)) rep("All spectra", nrow(df)) else as.character(df[[group]])
  levels_g <- names(sort(table(g), decreasing = TRUE))  # largest group drawn first, smaller on top
  cols <- setNames(c("#1f77b4", "#d62728", "#2ca02c", "#9467bd")[seq_along(levels_g)], levels_g)
  label <- paste0(levels_g, " (n = ", as.vector(table(g)[levels_g]), ")")
  if (!is.null(group)) label <- paste(group, "=", label)

  if (!is.null(file)) {
    png(file, width = 2400, height = 1000, res = 200)
    on.exit(dev.off())
  }
  par(mfrow = c(1, 2), mar = c(4.5, 4.5, 2.5, 1))
  ylim <- range(refl, na.rm = TRUE)

  # Panel 1: all spectra, drawn semi-transparent
  plot(range(wl), ylim, type = "n", xlab = "Wavelength (nm)", ylab = "Reflectance",
       main = paste0("Spectra (n = ", nrow(refl), ")"))
  for (lv in levels_g) {
    matlines(wl, t(refl[g == lv, , drop = FALSE]), lty = 1,
             col = adjustcolor(cols[lv], alpha.f = 0.05))
  }
  legend("bottomright", label, col = cols, lwd = 2, bty = "n")

  # Panel 2: mean +/- 1 SD per group
  plot(range(wl), ylim, type = "n", xlab = "Wavelength (nm)", ylab = "Reflectance",
       main = expression(bold("Mean" %+-% "1 SD")))
  for (lv in levels_g) {
    r   <- refl[g == lv, , drop = FALSE]
    mu  <- colMeans(r, na.rm = TRUE)
    sdv <- apply(r, 2, sd, na.rm = TRUE)
    polygon(c(wl, rev(wl)), c(mu + sdv, rev(mu - sdv)),
            col = adjustcolor(cols[lv], alpha.f = 0.25), border = NA)
    lines(wl, mu, col = cols[lv], lwd = 2)
  }
  legend("bottomright", label, col = cols, lwd = 2, bty = "n")

  invisible(NULL)
}
