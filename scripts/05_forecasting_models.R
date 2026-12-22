# ============================================================
# 05_forecasting_models.R
# Fit the three models on the TRAINING window (first 30 months) and forecast the
# final 6 months (the holdout). The test months are never used for fitting.
# ============================================================
source("scripts/00_setup.R"); source("scripts/00_model_functions.R")
message("== 05 Forecasting models (chronological holdout) ==")
monthly <- read_monthly()
n <- nrow(monthly); n_train <- n - HOLDOUT_N
message("Training: ", format(monthly$period[1]), " to ", format(monthly$period[n_train]), " (", n_train, " months)")
message("Test    : ", format(monthly$period[n_train + 1]), " to ", format(monthly$period[n]), " (", HOLDOUT_N, " months)")

hold <- list(); specs <- list()
for (v in names(TARGETS)) {
  y_all <- make_ts(monthly, v); y_tr <- window(y_all, end = time(y_all)[n_train])
  test_dates <- monthly$period[(n_train + 1):n]; actual <- as.numeric(y_all)[(n_train + 1):n]
  for (m in MODEL_NAMES) {
    fc <- safe_fit(y_tr, HOLDOUT_N, m)
    if (is.null(fc)) next
    hold[[paste(v, m)]] <- fc_tibble(fc, test_dates) %>% mutate(target = TARGETS[[v]], model = m, actual = actual)
    specs[[paste(v, m)]] <- tibble(target = TARGETS[[v]], model = m, fitted_specification = model_label(fc, m),
                                   AICc = if (m == "Seasonal naive") NA_real_ else round(fc$model$aicc, 1))
    message(sprintf("  %-12s %-15s -> %s", TARGETS[[v]], m, model_label(fc, m)))
  }
}
holdout <- bind_rows(hold)
write_csv(holdout, P$holdout_csv)
write_csv(bind_rows(specs), "outputs/model_specifications_holdout.csv")
message("Written: ", P$holdout_csv, " (", nrow(holdout), " rows) and outputs/model_specifications_holdout.csv")
print(bind_rows(specs), width = Inf)
