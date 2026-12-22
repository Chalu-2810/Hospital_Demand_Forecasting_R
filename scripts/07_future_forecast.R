# ============================================================
# 07_future_forecast.R
# Refit the SELECTED model (from outputs/selected_models.csv) on all 36 months and
# forecast the next 3 months (Apr - Jun 2019, i.e. the 3 months after the dataset ends).
# Outputs: attendance_forecast.csv, admissions_forecast.csv, plots/future_forecast.png
# Intervals: (1) model-based 80/95% (as produced by the model);
#            (2) "out-of-sample" 80/95% = point forecast +/- z * rolling-origin RMSE, offered because
#                the rolling-origin check showed the model-based 80% bands covered fewer actuals than 80%.
# ============================================================
source("scripts/00_setup.R"); source("scripts/00_model_functions.R")
message("== 07 Future forecast ==")
monthly <- read_monthly(); n <- nrow(monthly)
sel <- read_csv(P$selected_csv, show_col_types = FALSE)
cmp <- read_csv(P$compare_csv, show_col_types = FALSE)
future_dates <- seq(max(monthly$period) %m+% months(1), by = "month", length.out = FC_H)

out_files <- c(attendances = P$att_fc_csv, admissions = P$adm_fc_csv)
all_fc <- list()
for (v in names(TARGETS)) {
  nm <- TARGETS[[v]]; y <- make_ts(monthly, v)
  chosen <- sel$selected_model[sel$target == nm]
  fc <- fit_forecast(y, FC_H, chosen)
  spec <- model_label(fc, chosen); message(sprintf("  %-12s selected: %s  (%s)", nm, chosen, spec))

  base <- fit_forecast(y, FC_H, "Seasonal naive")
  oos_rmse <- cmp %>% filter(target == nm, model == chosen, grepl("^Rolling", evaluation)) %>% pull(RMSE)
  last_year <- as.numeric(y)[(n - 11):(n - 12 + FC_H)]

  tb <- fc_tibble(fc, future_dates) %>%
    mutate(target = nm, selected_model = chosen, fitted_specification = spec,
           lo80_oos_error = forecast - qnorm(.90) * oos_rmse, hi80_oos_error = forecast + qnorm(.90) * oos_rmse,
           lo95_oos_error = forecast - qnorm(.975) * oos_rmse, hi95_oos_error = forecast + qnorm(.975) * oos_rmse,
           seasonal_naive_forecast = as.numeric(base$mean),
           same_month_last_year = last_year, change_vs_last_year_pct = 100 * (forecast / last_year - 1)) %>%
    relocate(target, selected_model, fitted_specification) %>%
    mutate(across(where(is.numeric) & !matches("pct"), ~ round(.x, 0)), change_vs_last_year_pct = round(change_vs_last_year_pct, 2))
  write_csv(tb, out_files[[v]]); message("  written ", out_files[[v]]); print(tb, width = Inf)
  all_fc[[v]] <- tb
  message(sprintf("  3-month total %s: %s (same 3 months last year: %s; %+.1f%%)", tolower(nm), comma(sum(tb$forecast)), comma(sum(last_year)), 100 * (sum(tb$forecast) / sum(last_year) - 1)))
}
fc_all <- bind_rows(all_fc)

# ---- Chart: history + forecast with intervals ----------------------------------
hist_df <- monthly %>% transmute(period, Attendances = attendances, Admissions = admissions) %>%
  pivot_longer(-period, names_to = "target", values_to = "value") %>% filter(period >= as.Date("2017-04-01"))
join_pt <- hist_df %>% group_by(target) %>% slice_max(period, n = 1) %>% ungroup() %>%
  transmute(target, period, forecast = value, lo80 = value, hi80 = value, lo95 = value, hi95 = value)
ribbon <- bind_rows(join_pt, fc_all %>% select(target, period, forecast, lo80, hi80, lo95, hi95))
p <- ggplot() +
  geom_ribbon(data = ribbon, aes(period, ymin = lo95, ymax = hi95, fill = "95% interval")) +
  geom_ribbon(data = ribbon, aes(period, ymin = lo80, ymax = hi80, fill = "80% interval")) +
  geom_line(data = hist_df, aes(period, value, colour = "Actual"), linewidth = 1) +
  geom_line(data = ribbon, aes(period, forecast, colour = "Forecast"), linewidth = 1.1, linetype = "dashed") +
  geom_point(data = fc_all, aes(period, forecast, colour = "Forecast"), size = 2.4) +
  facet_wrap(~target, ncol = 1, scales = "free_y") +
  scale_colour_manual(values = c(Actual = unname(COL["actual"]), Forecast = unname(COL["blue"]))) +
  scale_fill_manual(values = c("80% interval" = "#7FB3DA", "95% interval" = "#CFE3F2"), breaks = c("80% interval", "95% interval")) +
  scale_y_continuous(labels = label_number(scale_cut = cut_short_scale())) +
  scale_x_date(date_breaks = "3 months", date_labels = "%b %Y") +
  labs(title = "Three-month demand forecast: April - June 2019",
       subtitle = "Model-based 80% and 95% prediction intervals. Rolling-origin checks suggest these bands are optimistic (see report).",
       x = NULL, y = NULL, colour = NULL, fill = NULL, caption = paste0(CAPTION, "\nSelected model per series: lowest rolling-origin MAE")) + theme_proj()
save_plot(p, "future_forecast.png", h = 8)

writeLines(capture.output(sessionInfo()), "outputs/session_info.txt")
message("Session info saved to outputs/session_info.txt")
