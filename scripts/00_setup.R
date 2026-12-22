# ============================================================
# 00_setup.R  -  shared setup sourced by every script
# - finds the project root (so scripts work from RStudio, Rscript or run_project.R)
# - loads packages, defines paths, theme and error metrics
# ============================================================

# ---- 1. Find project root ------------------------------------
find_root <- function() {
  d <- normalizePath(getwd())
  for (i in 1:3) {
    if (file.exists(file.path(d, "run_project.R"))) return(d)
    d <- dirname(d)
  }
  stop("Cannot find project root (folder containing run_project.R). ",
       "Open the .Rproj / set the working directory to the project folder.")
}
ROOT <- find_root()
setwd(ROOT)

# ---- 2. Packages ---------------------------------------------
suppressPackageStartupMessages({
  library(tidyverse)   # dplyr, ggplot2, readr, tidyr, purrr, tibble ...
  library(lubridate)
  library(forecast)
  library(tseries)
  library(Metrics)
  library(scales)
})
# janitor is optional: used for name cleaning / duplicate checks if installed
HAS_JANITOR <- requireNamespace("janitor", quietly = TRUE)

# ---- 3. Paths -------------------------------------------------
P <- list(
  raw_csv      = "data/ae_attendances_raw.csv",
  rda          = "data/ae_attendances.rda",
  clean_csv    = "data/ae_attendances_cleaned.csv",
  monthly_csv  = "data/monthly_totals.csv",
  panel_csv    = "data/monthly_totals_complete_panel.csv",
  dq_csv       = "outputs/data_quality_report.csv",
  holdout_csv  = "outputs/holdout_forecasts.csv",
  rolling_csv  = "outputs/rolling_origin_results.csv",
  compare_csv  = "outputs/model_comparison.csv",
  selected_csv = "outputs/selected_models.csv",
  att_fc_csv   = "outputs/attendance_forecast.csv",
  adm_fc_csv   = "outputs/admissions_forecast.csv"
)
for (d in c("data", "outputs", "plots", "reports", "dashboard"))
  dir.create(d, showWarnings = FALSE)

# ---- 4. Constants ---------------------------------------------
HOLDOUT_N    <- 6    # final 6 months = test set
ROLL_INITIAL <- 24   # rolling-origin: smallest training window (months)
ROLL_H       <- 3    # rolling-origin horizon = the 3-month planning horizon
FC_H         <- 3    # future forecast horizon
SEED         <- 2024
set.seed(SEED)

# ---- 5. Plot theme and colours --------------------------------
COL <- c(actual = "#222222", blue = "#0072B2", orange = "#E69F00",
         green = "#009E73", red = "#D55E00", purple = "#CC79A7", grey = "#8A8F98")
MODEL_COL <- c("Seasonal naive" = "#E69F00", "ETS" = "#0072B2", "ARIMA" = "#009E73")
theme_proj <- function() {
  theme_minimal(base_size = 12) +
    theme(plot.title = element_text(face = "bold", size = 14),
          plot.subtitle = element_text(colour = "grey35"),
          plot.caption = element_text(colour = "grey45", size = 9, hjust = 0),
          panel.grid.minor = element_blank(), legend.position = "bottom")
}
CAPTION <- "Source: NHS England A&E data via NHSRdatasets::ae_attendances (Open Government Licence v3.0)"
save_plot <- function(p, file, w = 10, h = 5.6) {
  ggsave(file.path("plots", file), p, width = w, height = h, dpi = 300, bg = "white")
  message("  saved plots/", file)
}

# ---- 6. Error metrics ------------------------------------------
# MAPE is undefined when an actual value is 0, so zero actuals are excluded and counted.
mape_safe <- function(actual, pred) {
  ok <- actual != 0 & !is.na(actual)
  if (!any(ok)) return(NA_real_)
  100 * mean(abs((actual[ok] - pred[ok]) / actual[ok]))
}
n_zero_actuals <- function(actual) sum(actual == 0, na.rm = TRUE)
score <- function(actual, pred) {
  tibble(
    MAE      = Metrics::mae(actual, pred),
    RMSE     = Metrics::rmse(actual, pred),
    MAPE     = mape_safe(actual, pred),
    Bias     = mean(pred - actual),                 # >0 = over-forecast
    Bias_pct = 100 * mean(pred - actual) / mean(actual)
  )
}

# ---- 7. Monthly ts helper --------------------------------------
read_monthly <- function() {
  if (!file.exists(P$monthly_csv))
    stop("Run scripts/02_data_cleaning.R first (", P$monthly_csv, " not found).")
  read_csv(P$monthly_csv, show_col_types = FALSE)
}
make_ts <- function(m, col) {
  ts(m[[col]], start = c(year(min(m$period)), month(min(m$period))), frequency = 12)
}
TARGETS <- c(attendances = "Attendances", admissions = "Admissions")
