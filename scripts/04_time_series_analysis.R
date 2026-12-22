# ============================================================
# 04_time_series_analysis.R
# Trend, STL decomposition, stationarity (ADF), ACF/PACF, seasonal strength.
# Only 36 monthly points (3 annual cycles) are available: seasonal results are
# indicative, not precise. This limitation is repeated in the report.
# ============================================================
source("scripts/00_setup.R")
message("== 04 Time-series analysis ==")
monthly <- read_monthly()

ts_list <- lapply(c(attendances = "attendances", admissions = "admissions"), function(v) make_ts(monthly, v))
diag_rows <- list()

for (v in names(ts_list)) {
  y <- ts_list[[v]]; nm <- TARGETS[[v]]

  # ---- STL decomposition (periodic seasonal; robust to the odd outlier) ----
  fit <- stl(y, s.window = "periodic", robust = TRUE)
  comp <- as_tibble(fit$time.series) %>%
    mutate(period = monthly$period, observed = as.numeric(y)) %>%
    pivot_longer(c(observed, trend, seasonal, remainder), names_to = "component", values_to = "value") %>%
    mutate(component = factor(component, levels = c("observed", "trend", "seasonal", "remainder"),
                              labels = c("Observed", "Trend", "Seasonal (repeats every year)", "Remainder")))
  pd <- ggplot(comp, aes(period, value)) +
    geom_line(colour = if (v == "attendances") COL["blue"] else COL["green"], linewidth = .9) +
    facet_wrap(~component, ncol = 1, scales = "free_y") +
    scale_x_date(date_breaks = "6 months", date_labels = "%b %Y") +
    scale_y_continuous(labels = label_number(scale_cut = cut_short_scale())) +
    labs(title = paste("STL decomposition of monthly", tolower(nm)),
         subtitle = "Only 3 annual cycles: the seasonal shape is an estimate from 3 observations per calendar month",
         x = NULL, y = NULL, caption = CAPTION) + theme_proj()
  save_plot(pd, if (v == "attendances") "seasonal_decomposition.png" else "seasonal_decomposition_admissions.png", h = 8)

  # ---- Strength of trend and seasonality (Wang, Smith & Hyndman 2006) ----
  tt <- fit$time.series[, "trend"]; ss <- fit$time.series[, "seasonal"]; rr <- fit$time.series[, "remainder"]
  Ft <- max(0, 1 - var(rr) / var(tt + rr)); Fs <- max(0, 1 - var(rr) / var(ss + rr))

  # ---- Stationarity: ADF on levels and first differences ---------------------
  adf_l <- suppressWarnings(adf.test(y)); adf_d <- suppressWarnings(adf.test(diff(y)))
  kpss_l <- suppressWarnings(kpss.test(y))
  diag_rows[[v]] <- tibble(
    series = nm, n_months = length(y),
    trend_strength = round(Ft, 3), seasonal_strength = round(Fs, 3),
    ADF_levels_p = round(adf_l$p.value, 4), ADF_diff_p = round(adf_d$p.value, 4), KPSS_levels_p = round(kpss_l$p.value, 4),
    ndiffs = forecast::ndiffs(y), nsdiffs_unusable_n_lt_2_cycles = tryCatch(forecast::nsdiffs(y), error = function(e) NA_integer_),
    peak_month = month.abb[which.max(tapply(ss, cycle(ss), mean))], trough_month = month.abb[which.min(tapply(ss, cycle(ss), mean))],
    linear_trend_per_month = round(coef(lm(as.numeric(y) ~ seq_along(y)))[2]),
    trend_growth_pct_first_to_last = round(100 * (tt[length(tt)] / tt[1] - 1), 2))

  # ---- ACF / PACF (on levels and on first differences) -------------------------
  png(file.path("plots", paste0("acf_pacf_", v, ".png")), width = 3000, height = 1800, res = 300, bg = "white")
  par(mfrow = c(2, 2), mar = c(4, 4, 3, 1))
  Acf(y, lag.max = 18, main = paste(nm, "- ACF (levels)")); Pacf(y, lag.max = 18, main = paste(nm, "- PACF (levels)"))
  Acf(diff(y), lag.max = 18, main = paste(nm, "- ACF (first differences)")); Pacf(diff(y), lag.max = 18, main = paste(nm, "- PACF (first differences)"))
  dev.off(); message("  saved plots/acf_pacf_", v, ".png")
}

ts_diag <- bind_rows(diag_rows)
write_csv(ts_diag, "outputs/time_series_diagnostics.csv")
print(ts_diag, width = Inf)
message("\nADF null hypothesis = unit root (non-stationary): p < 0.05 suggests stationary. ",
        "KPSS null = stationary: p < 0.05 suggests non-stationary. With n = 36 both tests have low power.")
