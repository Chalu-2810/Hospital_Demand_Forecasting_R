# Hospital Demand Forecasting Using R
live demo:https://01a29cd0-0279-ef07-3517-c968ebbecd85.share.connect.posit.cloud/

Forecasting NHS England A&E attendances and emergency admissions with time-series models, evaluated chronologically, with planning guidance and an interactive dashboard. Built on **real** public data (`ae_attendances`, NHSRdatasets), April 2016 - March 2019.

## 1. Business problem
Hospital managers must fix staffing, rota and capacity plans weeks ahead of demand. This project asks: *how well can monthly emergency-department demand be forecast three months ahead, and how uncertain is that forecast?* It compares a simple baseline (seasonal naive) with ETS and ARIMA, picks the best model per series from out-of-sample evidence, and turns the result into planning guidance.

## 2. Dataset
| | |
|---|---|
| Name / package | `ae_attendances` in R package **NHSRdatasets** |
| Original source | NHS England, Statistical Work Areas - A&E Waiting Times and Activity |
| Licence | Open Government Licence v3.0 (details: `LICENSE_DATA.md`) |
| Size | 12,765 rows x 6 columns; 274 anonymised providers; 36 months |
| Columns | `period`, `org_code`, `type` (1 / 2 / other), `attendances`, `breaches`, `admissions` |

The real data is included: `data/ae_attendances.rda` (the package object, unchanged) and `data/ae_attendances_raw.csv` (exported from R, unmodified). **No synthetic data is used anywhere.**

## 3. Technologies
R 4.3.3 | tidyverse (dplyr, ggplot2, readr, tidyr, purrr) | lubridate | forecast | tseries | Metrics | scales | gridExtra | knitr / rmarkdown | Shiny | janitor and NHSRdatasets (optional). Memo PDF: headless Chromium via Python Playwright (optional; fallback below). Tested package versions are listed in `requirements.R` and `outputs/session_info.txt`.

## 4. Project structure
```
Hospital-Demand-Forecasting-R/
|-- data/
|   |-- ae_attendances.rda               real dataset (NHSRdatasets object, unchanged)
|   |-- ae_attendances_raw.csv           raw export (unmodified)
|   |-- ae_attendances_cleaned.csv       same rows + typed columns + quality flags
|   |-- monthly_totals.csv               monthly aggregation (primary series)
|   `-- monthly_totals_complete_panel.csv  sensitivity series
|-- scripts/
|   |-- 00_setup.R, 00_model_functions.R shared setup, metrics, model definitions
|   |-- 01_data_loading.R                load real data, inspect, save raw CSV
|   |-- 02_data_cleaning.R               quality checks, flags, cleaned CSV, monthly aggregation
|   |-- 03_exploratory_analysis.R        EDA charts
|   |-- 04_time_series_analysis.R        STL, ADF/KPSS, ACF/PACF
|   |-- 05_forecasting_models.R          fit Seasonal naive / ETS / ARIMA on the training window
|   |-- 06_model_evaluation.R            holdout + rolling-origin, selection, comparison charts
|   |-- 07_future_forecast.R             3-month forecast with 80% / 95% intervals
|   `-- make_memo_pdf.py                 memo HTML -> PDF (optional)
|-- outputs/                             all CSV results (model_comparison, forecasts, data_quality_report, ...)
|-- plots/                               PNG charts (300 dpi)
|-- dashboard/app.R                      Shiny dashboard
|-- reports/
|   |-- Hospital_Demand_Forecasting_Report.Rmd / .html   full report
|   `-- Hospital_Demand_Planning_Memo.Rmd / .html / .pdf  2-page planning memo
|-- requirements.R   run_project.R   LICENSE_DATA.md   README.md
```

## 5. Installation
1. Install R (>= 4.3) and, optionally, RStudio. Open `Hospital-Demand-Forecasting-R.Rproj`.
2. `source("requirements.R")` installs the CRAN packages. `NHSRdatasets` and `janitor` are optional: without them the scripts load `data/ae_attendances.rda` and skip name cleaning.
3. Optional, for the memo PDF: Python 3 with `pip install playwright` and `playwright install chromium`. Otherwise open `reports/Hospital_Demand_Planning_Memo.html` in a browser and print to PDF (A4).

## 6. Running
```r
source("run_project.R")          # all 7 scripts, both reports, output check (about 1 minute)
shiny::runApp("dashboard")       # interactive dashboard
```
Shell: `Rscript run_project.R` (add `--no-reports` to skip rendering). Scripts can also be run one by one in order 01 to 07.

## 7. Methodology
- **Data handling.** Raw data kept unchanged. Nothing is silently dropped or imputed: the cleaned file has the same rows as the raw file, with flags for implausible rows and statistical outliers. Every check is written to `outputs/data_quality_report.csv`.
- **Aggregation.** All-organisation monthly totals (primary). Because the set of reporting organisations varies by month, a complete-panel series (only series present in all 36 months) is used as a sensitivity check.
- **Time-series analysis.** STL decomposition, trend and seasonal strength, ADF and KPSS tests, ACF/PACF. With 36 points the tests conflict, and this is reported, not hidden.
- **Models.** Seasonal naive (baseline); ETS (`ets`, automatic form); ARIMA (`auto.arima`, full search). One definition of each model is shared by all scripts (`00_model_functions.R`).
- **Evaluation (chronological only).** (a) Holdout: train on the first 30 months, test on the final 6. (b) Rolling origin: training windows of 24-33 months, each forecasting 3 months (10 origins x 3 horizons = 30 forecasts per model per series). Metrics: MAE, RMSE, MAPE (zero actuals excluded; none occur), bias (forecast minus actual).
- **Selection rule, fixed in advance:** lowest rolling-origin MAE; the holdout and the complete-panel series serve as confirmation checks.
- **Forecast.** The selected model is refitted on all 36 months and forecasts April - June 2019 with model-based 80% / 95% intervals plus a wider error-based band (because model intervals proved too narrow).

## 8. Model evaluation results
All values below are generated by the pipeline (`outputs/model_comparison.csv`). Bias is forecast minus actual (negative = under-forecast).

**Rolling-origin evaluation (30 forecasts per model, 3-month horizon)**

| Series | Model | MAE | RMSE | MAPE % | Bias | Bias % |
|---|---|---:|---:|---:|---:|---:|
| Admissions | ARIMA | 3,997 | 5,709 | 1.00 | -1,865 | -0.47 |
| Admissions | ETS | 6,009 | 7,876 | 1.50 | -4,272 | -1.07 |
| Admissions | Seasonal naive | 25,384 | 25,567 | 6.38 | -25,384 | -6.38 |
| Attendances | ARIMA | 49,021 | 62,879 | 2.35 | -26,029 | -1.26 |
| Attendances | ETS | 71,982 | 98,094 | 3.43 | -58,923 | -2.85 |
| Attendances | Seasonal naive | 81,774 | 87,255 | 3.94 | -81,774 | -3.95 |

**Holdout evaluation (final 6 months, Oct 2018 - Mar 2019)**

| Series | Model | MAE | RMSE | MAPE % | Bias | Bias % |
|---|---|---:|---:|---:|---:|---:|
| Admissions | ARIMA | 2,353 | 3,469 | 0.57 | -663 | -0.16 |
| Admissions | ETS | 7,874 | 9,473 | 1.95 | -7,874 | -1.94 |
| Admissions | Seasonal naive | 25,632 | 25,857 | 6.31 | -25,632 | -6.31 |
| Attendances | ARIMA | 37,705 | 39,275 | 1.83 | -4,570 | -0.22 |
| Attendances | ETS | 61,029 | 76,869 | 2.96 | -53,614 | -2.59 |
| Attendances | Seasonal naive | 84,304 | 92,891 | 4.09 | -84,304 | -4.08 |

**Selection**

| Series | Selected | Rolling MAE | Baseline rolling MAE | Change vs baseline | Holdout winner agrees | Complete-panel winner agrees |
|---|---|---:|---:|---:|---|---|
| Attendances | ARIMA | 49,021 | 81,774 | -40.1% | True | True |
| Admissions | ARIMA | 3,997 | 25,384 | -84.3% | True | True |

**Interval check.** The selected model's 80% interval contained 57% (attendances) and 77% (admissions) of rolling-origin actuals, below the nominal 80%. The model-based intervals are too narrow; use the wider error-based band for buffers.

## 9. Forecast, April - June 2019
Selected model: ARIMA for both series (ARIMA(0,1,0)(0,1,0)[12] for attendances, ARIMA(1,1,0)(0,1,0)[12] for admissions).

**Attendances**

| Month | Forecast | 80% interval | 95% interval | Wider 80% (error-based) | vs same month 2018 |
|---|---:|---|---|---|---:|
| Apr 2019 | 2,102,134 | 2,052,073 - 2,152,195 | 2,025,573 - 2,178,695 | 2,021,551 - 2,182,717 | +5.9% |
| May 2019 | 2,282,223 | 2,211,426 - 2,353,020 | 2,173,949 - 2,390,497 | 2,201,640 - 2,362,806 | +5.4% |
| Jun 2019 | 2,211,707 | 2,124,999 - 2,298,415 | 2,079,099 - 2,344,315 | 2,131,124 - 2,292,290 | +5.6% |

**Admissions**

| Month | Forecast | 80% interval | 95% interval | Wider 80% (error-based) | vs same month 2018 |
|---|---:|---|---|---|---:|
| Apr 2019 | 400,709 | 395,609 - 405,809 | 392,909 - 408,509 | 393,393 - 408,026 | +6.6% |
| May 2019 | 423,597 | 417,615 - 429,578 | 414,448 - 432,745 | 416,280 - 430,913 | +6.2% |
| Jun 2019 | 407,815 | 400,680 - 414,950 | 396,903 - 418,727 | 400,499 - 415,131 | +6.5% |

These are the three months after the dataset ends and were not compared with actuals; no accuracy is claimed for them. Accuracy evidence is the backtesting above.

## 10. Outputs
| Output | File |
|---|---|
| Cleaned dataset | `data/ae_attendances_cleaned.csv` |
| Data-quality report | `outputs/data_quality_report.csv` |
| Model comparison table | `outputs/model_comparison.csv` (plus `rolling_origin_results.csv`, `holdout_forecasts.csv`, `selected_models.csv`) |
| Forecasts | `outputs/attendance_forecast.csv`, `outputs/admissions_forecast.csv` |
| EDA charts | `plots/demand_trend.png`, `admissions_trend.png`, `breaches_trend.png`, `department_demand.png`, `provider_demand.png`, `yoy_comparison.png`, `attendance_admission_trends.png`, `correlation_attendance_admissions.png` |
| Time-series charts | `plots/seasonal_decomposition.png`, `seasonal_decomposition_admissions.png`, `acf_pacf_*.png` |
| Model charts | `plots/model_comparison.png`, `actual_vs_predicted.png`, `future_forecast.png` |
| Reports | `reports/Hospital_Demand_Forecasting_Report.html`, `reports/Hospital_Demand_Planning_Memo.pdf` |
| Dashboard | `dashboard/app.R` |

## 11. Key findings
- Demand grew steadily: attendances +2.0% then +4.2%, admissions +4.7% then +6.8% (2017/18, 2018/19).
- Strong seasonality is estimated (seasonal strength 0.933 attendances, 0.93 admissions), but from only three annual cycles.
- ARIMA had the lowest MAE, RMSE and MAPE for both series in all three evaluations (rolling origin, holdout, complete-panel sensitivity), and beat the seasonal naive baseline. The advantage comes mainly from correcting for trend: the baseline ignores growth and is biased low.
- ETS beat the baseline on MAE and MAPE in both series but not ARIMA; on rolling-origin RMSE for attendances it was worse than the baseline (98,094 vs 87,255), so "better than baseline" depends on the metric.
- 4-hour breach pressure is strongly seasonal: higher in winter although winter attendance volumes are no higher than spring.
- Model-based prediction intervals are too narrow (section 8).

## 12. Testing status (what was actually executed)
Tested in this development environment (Linux, R 4.3.3):
- Executed end-to-end from a clean state (all generated files deleted): `Rscript run_project.R` run from a different working directory, exit code 0, about 62 seconds, all expected outputs created. Re-run results were identical (same forecasts, same selections, same MD5 of the raw CSV).
- The real dataset was obtained from the NHSRdatasets GitHub repository (12,765 rows) and exported to CSV by R.
- Both reports rendered with all 13 charts embedded; the memo PDF is 2 pages.
- The ARIMA forecast for October 2018 was verified by hand against its formula, and the holdout fit was checked for leakage (training window ends September 2018).
- Dashboard: all outputs rendered under `shiny::testServer` in two input states, and the live app was opened in headless Chromium (three tabs, no errors).
- Script 01 was run in both data-source modes: bundled `.rda` fallback, and the "NHSRdatasets installed" branch using a local stand-in package that contains the same real object. The raw CSV was byte-identical in both.

**Not tested:**
- The genuine CRAN `NHSRdatasets` package and `janitor` could not be installed here (CRAN was not reachable), so the `janitor::clean_names()` branch has not been run. It is a no-op on these already-clean column names.
- RStudio, Windows or macOS, R versions other than 4.3.3, and newer package versions.
- The automatic memo-PDF step needs Python and Playwright; it was tested only here.

## 13. Limitations
1. 36 monthly observations only: seasonal estimates and model rankings are uncertain; ADF and KPSS disagree.
2. Unbalanced panel: 226 / 237 organisations report per month; only 281 of 428 organisation-department series are present in all months.
3. Admissions are recorded as zero for most Type 2 and "other" rows, so admissions behave as a major-A&E measure. This is an observation from the data, not stated in the package documentation.
4. Ten overlapping rolling origins: no formal significance test of model differences.
5. The winning ARIMA is a very simple differencing model; it works because growth was steady and could fail after a shock.
6. No covariates (weather, influenza, policy, holidays).
7. National totals do not describe any individual hospital. Attendances and admissions must **not** be converted into bed numbers without length-of-stay and occupancy data.
8. Historical data (2016-2019); the forecast cannot be validated with this dataset.

## 14. Future improvements
Provider-level forecasts with hierarchical reconciliation; later NHS England releases to test through shocks; dynamic regression with covariates; conformal or bootstrap prediction intervals; Diebold-Mariano tests with more origins; bed forecasts using length-of-stay and occupancy data.

## Licence and attribution
Contains public sector information licensed under the Open Government Licence v3.0. Source: NHS England. See `LICENSE_DATA.md`.
