# Data dictionary

Missing values: NA

## ovendry_spectra.csv

One row per spectrum (replicate measurement).

| Column | Type | Description |
|---|---|---|
| DryspecName | text | Spectrum name after curation; unique key linking to `ovendry_metadata.csv` |
| DryspecID | text | DryspecName without project prefix and replicate number |
| SampleID | integer | Leaf sample identifier |
| SubsampleID | text | SampleID plus subsample code; identical for microwaved and non-microwaved measurements of the same sample |
| FreshjoinID | text | SampleID_subsample used to match fresh-leaf spectra; samples without a subsample get "O" |
| Microwaved | logical | TRUE if the sample was microwaved before oven drying; FALSE if the name contains "nm" (not microwaved) |
| Replicate | text | Replicate number from the instrument file name, zero-padded |
| X350 … X2500 | numeric | Jump-corrected reflectance at each wavelength (nm), 1 nm spacing; unitless (0–1) |

## ovendry_metadata.csv

| Column | Type | Description |
|---|---|---|
| DryspecName | text | Key linking to `ovendry_spectra.csv` |
| DryspecID | text | Key linking to `ovendry_spectra.csv`; DryspecName without project prefix and replicate number |
| Raw_File_Name | text | Original instrument file name (before renaming), without extension |
| Session | text | Measurement session folder, `<YYYYMMDD>_<Operator>` |
| Operator | text | Person who took the measurement |
| Measurement_Date | date | Date the spectrum was saved (YYYY-MM-DD) |
| Measurement_Time | time | Time the spectrum was saved, local time of the instrument computer (HH:MM:SS) |
| WhiteRef_DateTime | datetime | Time of the most recent white reference (YYYY-MM-DD HH:MM:SS) |
| Program_Version | text | ASD acquisition software version |
| Instrument_Serial_Number | text | ASD instrument serial number |
| Notes | text | Free-text notes about the measurement well. NA if no well-specific note was recorded |
| QC_Flag | text | Semicolon-separated list of QC checks failed by this measurement (e.g. `band_lower;flat_spectrum`). NA if the measurement passed all checks. See https://github.com/EnSpec/enspec-qc |
