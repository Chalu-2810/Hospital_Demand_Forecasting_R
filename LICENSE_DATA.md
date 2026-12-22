# Data source and licence

## Dataset
`ae_attendances` - monthly NHS England Accident & Emergency attendances, 4-hour breaches and emergency admissions by provider and department type, **April 2016 - March 2019** (12,765 rows, 274 anonymised providers).

| Field | Meaning |
|---|---|
| `period` | Month (first day of month) |
| `org_code` | Anonymised NHS provider (trust) code |
| `type` | Department type: `1`, `2` or `other` |
| `attendances` | A&E attendances |
| `breaches` | Attendances that breached the 4-hour target |
| `admissions` | Attendances that resulted in a hospital admission |

The package vignette defines `type` only as "1, 2, or other". The descriptions used in this project (Type 1 = major consultant-led A&E; Type 2 = single-specialty; other = minor injury units / walk-in centres) follow standard NHS A&E department-type definitions and are not stated in the package vignette.

## Where the data came from
| | |
|---|---|
| R package | **NHSRdatasets** (NHS-R Community) - object `ae_attendances` |
| Package documentation | https://nhs-r-community.github.io/NHSRdatasets/articles/ae_attendances.html |
| Package repository | https://github.com/nhs-r-community/NHSRdatasets |
| File used in this project | `ae_attendances.rda`, downloaded from `https://raw.githubusercontent.com/nhs-r-community/NHSRdatasets/main/data/ae_attendances.rda` (stored unchanged as `data/ae_attendances.rda`; MD5 `33e010596d480dd40dda40555a0b27b2`) |
| Original publisher | NHS England - Statistical Work Areas: A&E Waiting Times and Activity, https://www.england.nhs.uk/statistics/statistical-work-areas/ae-waiting-times-and-activity/ |

`data/ae_attendances_raw.csv` is the same table exported from R without modification (`type` and `org_code` written as text).

## Licence
- **Data:** the package vignette states the data "is available under the Open Government Licence v3.0" - https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/ . Attribution: *Contains public sector information licensed under the Open Government Licence v3.0. Source: NHS England.*
- **NHSRdatasets package:** declares the licence **CC0** in its `DESCRIPTION` file (the package wrapper); the vignette states OGL v3.0 for the NHS England data inside it.
- **Project code and reports in this repository:** provided for educational/portfolio use.

If you reuse the data, check the licence terms at the original NHS England source.

## Known data limitations (summary; see the report)
- Only 36 monthly observations; annual seasonality rests on three cycles.
- Unbalanced panel: 226-237 organisations report per month; only 281 of 428 organisation-department series appear in all 36 months.
- Admissions are recorded as zero for most Type 2 and "other" rows, so admissions are effectively a Type 1 measure.
- One row has admissions greater than attendances (flagged, kept).
- Data are anonymised and aggregated; no patient-level information.
- No independent audit of the NHS source data was performed.
