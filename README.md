# AVUELO oven-dried leaf spectra processing

Code used to generate the oven-dried leaf reflectance dataset published at the NASA ORNL DAAC:
**[dataset citation and DOI — add when available]**

This repository documents how the published files were produced from raw ASD spectrometer files: how jump correction was applied, how measurement metadata were extracted, and how sample names were curated.

## Processing summary

1. **Metadata** is read from each raw `.asd` file header: measurement date and time, time of the most recent white reference, instrument serial number, and software version. Operator and session are parsed from the folder name.
2. **Jump correction** removes offsets between the three ASD detectors at 1000 nm (VNIR/SWIR1) and 1800 nm (SWIR1/SWIR2). An additive correction is applied with SWIR1 held fixed. Adapted from [SpectralPredictR](https://github.com/krkovach/SpectralPredictR) (accessed 2025-09-25).
3. **Curation** removes measurements superseded by remeasurements and corrects mislabeled sample names. The original file name is preserved in `Raw_File_Name`. Per-sample notes and QC flags from [enspec-qc](https://github.com/EnSpec/enspec-qc) are joined into the metadata output.

No normalization, smoothing, or resampling is applied. Spectra are replicate-level and not averaged.

## Sample names

Format: `avuelo_<SampleID>[_<subsample>][_nm]_<replicate>`, e.g. `avuelo_1793_n_00000`, `avuelo_1768_x_nm_00005`

- `nm` = not microwaved; names without `nm` were microwaved prior to drying
- `x` = placeholder used when there is no subsample distinction in a non-microwaved sample

## Running the code

Requires R and the packages recorded in `renv.lock`.

1. Open `avuelo_process_dryspec.Rproj` and run `renv::restore()` to install packages.
2. Copy `config_template.R` to `config.R` and set your local paths to the raw `.asd` files, the external notes file, and the enspec-qc flags folder.
3. Run `scripts/01_process_dryspec.R`, then `scripts/02_compile_dryspec_dataset.R`.

Outputs are written to `data/output/` (not tracked).

## Related

- Published dataset: **[DOI — add when available]**
- QC pipeline: https://github.com/EnSpec/enspec-qc

## License

Code: see `LICENSE`.

## Citation

Sarah Graves. (2026). sjgraves/avuelo-dryspec-processing: Initial release (Version v1.0.0). Zenodo. https://doi.org/10.5281/ZENODO.24987720
