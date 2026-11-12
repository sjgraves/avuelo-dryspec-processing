# Data dictionary

Missing values: [define, e.g. blank or -9999 per DAAC guidance]

## ovendry_spectra.csv

One row per spectrum (replicate measurement).

| Column | Type | Units | Description |
|---|---|---|---|
| DryspecName | text | – | Spectrum name after curation; unique key linking to `ovendry_metadata.csv` |
| DryspecID | text | – | DryspecName without project prefix and replicate number |
| SampleID | integer | – | Leaf sample identifier |
| SubsampleID | text | – | SampleID plus subsample code; identical for microwaved and non-microwaved measurements of the same sample |
| FreshjoinID | text | – | SampleID_subsample used to match fresh-leaf spectra; samples without a subsample get "O" |
| Microwaved | logical | – | TRUE if the sample was microwaved before oven drying (name has no "nm" code) |
| Replicate | text | – | Replicate number from the instrument file name, zero-padded |
| X350 … X2500 | numeric | unitless (0–1) | Jump-corrected reflectance at each wavelength (nm), 1 nm spacing |

## ovendry_metadata.csv

| Column | Type | Units | Description |
|---|---|---|---|
| DryspecName | text | – | Key linking to `ovendry_spectra.csv` |
| Raw_File_Name | text | – | Original instrument file name (before renaming), without extension |
| Session | text | – | Measurement session folder, `<YYYYMMDD>_<Operator>` |
| Operator | text | – | Person who took the measurement |
| Measurement_Date | date | YYYY-MM-DD | Date the spectrum was saved |
| Measurement_Time | time | HH:MM:SS | Time the spectrum was saved; local time of the instrument computer [time zone] |
| WhiteRef_DateTime | datetime | YYYY-MM-DD HH:MM:SS | Time of the most recent white reference [time zone] |
| Program_Version | text | – | ASD acquisition software version |
| Instrument_Serial_Number | text | – | ASD instrument serial number |

Instrument: ASD [model], [foreoptic / contact probe / leaf clip], [white reference panel].
