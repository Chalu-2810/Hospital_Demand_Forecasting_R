# ============================================================
# 06_model_evaluation.R
# (a) Holdout evaluation: final 6 months, models fitted on the first 30.
# (b) Rolling-origin evaluation: training window grows from 24 to 33 months and each
#     origin forecasts the next 3 months (10 origins x 3 horizons = 30 forecasts per model).
# (c) Model selection using a rule declared BEFORE looking at results:
#       SELECTION RULE: for each target, choose the model with the lowest rolling-origin MAE
#       (3-month horizon = the planning horizon; 30 forecast errors vs only 6 in the holdout).
#       The 6-month holdout is reported as a confirmation check; disagreement is flagged.
#       The seasonal naive baseline is only "beaten" if a model has a lower rolling MAE.
# (d) Sensitivity: the same rolling-origin test on the complete-panel series.
# Metrics: MAE, RMSE, MAPE (zero actuals excluded; none occur here), bias (forecast - actual).
# ============================================================
source("scripts/00_setup.R"); source("scripts/00_model_functions.R")
message("== 06 Model evaluation ==")
monthly <- read_monthly(); n <- nrow(monthly)
holdout <- read_csv(P$holdout_csv, show_col_types = FALSE)

# ---- (a) Holdout metrics ------------------------------------------------
hold_scores <- holdout %>% group_by(target, model) %>%
  group_modify(~ bind_cols(score(.x$actual, .x$forecast),
                           tibble(coverage80 = mean(.x$actual >= .x$lo80 & .x$actual <= .x$hi80) * 100,
                                  coverage95 = mean(.x$actual >= .x$lo95 & .x$actual <= .x$hi95) * 100,
                                  n_zero_actuals = n_zero_actuals(.x$actual)))) %>%
  ungroup() %>% mutate(evaluation = paste0("Holdout (", HOLDOUT_N, " months)"))

# ---- (b) Rolling-origin ---------------------------------------------------
rolling_one <- function(series_df, label) {
  out <- list()
  for (v in names(TARGETS)) {
    y_all <- make_ts(series_df, v); vals <- as.numeric(y_all); dts <- series_df$period
    for (n_tr in ROLL_INITIAL:(n - ROLL_H)) {
      y_tr <- window(y_all, end = time(y_all)[n_tr]); idx <- (n_tr + 1):(n_tr + ROLL_H)
      for (m in MODEL_NAMES) {
        fc <- safe_fit(y_tr, ROLL_H, m); if (is.null(fc)) next
        out[[length(out) + 1]] <- fc_tibble(fc, dts[idx]) %>%
          mutate(series = label, target = TARGETS[[v]], model = m, origin_end = dts[n_tr], horizon = 1:ROLL_H, actual = vals[idx])
      }
    }
  }
  bind_rows(out)
}
message("Rolling-origin on all-organisation totals ...")
roll <- rolling_one(monthly, "All organisations")
write_csv(roll, P$rolling_csv)
message("Rolling-origin sensitivity on complete-panel totals ...")
panel <- read_csv(P$panel_csv, show_col_types = FALSE)
roll_panel <- rolling_one(panel, "Complete panel")

roll_scores <- function(d) d %>% group_by(target, model) %>%
  group_modify(~ bind_cols(score(.x$actual, .x$forecast),
                           tibble(coverage80 = mean(.x$actual >= .x$lo80 & .x$actual <= .x$hi80) * 100,
                                  coverage95 = mean(.x$actual >= .x$lo95 & .x$actual <= .x$hi95) * 100,
                                  n_zero_actuals = n_zero_actuals(.x$actual), n_forecasts = nrow(.x)))) %>% ungroup()
roll_sc  <- roll_scores(roll)  %>% mutate(evaluation = paste0("Rolling origin (", ROLL_H, "-month horizon)"))
panel_sc <- roll_scores(roll_panel) %>% mutate(evaluation = "Sensitivity: complete-panel, rolling origin")

# By horizon (does error grow with horizon?)
by_h <- roll %>% group_by(target, model, horizon) %>% summarise(MAE = Metrics::mae(actual, forecast), MAPE = mape_safe(actual, forecast), .groups = "drop")
write_csv(by_h, "outputs/rolling_error_by_horizon.csv")

# ---- Comparison table -------------------------------------------------------
cmp <- bind_rows(hold_scores, roll_sc, panel_sc) %>%
  mutate(across(c(MAE, RMSE, Bias), ~ round(.x, 0)), across(c(MAPE, Bias_pct, coverage80, coverage95), ~ round(.x, 2))) %>%
  select(target, evaluation, model, MAE, RMSE, MAPE, Bias, Bias_pct, coverage80, coverage95, n_zero_actuals, n_forecasts) %>%
  arrange(target, evaluation, MAE)
write_csv(cmp, P$compare_csv)

# ---- (c) Selection -----------------------------------------------------------
base_mae <- roll_sc %>% filter(model == "Seasonal naive") %>% select(target, base_mae = MAE)
sel <- roll_sc %>% left_join(base_mae, by = "target") %>% group_by(target) %>% arrange(MAE, .by_group = TRUE) %>% slice(1) %>% ungroup() %>%
  transmute(target, selected_model = model, rolling_MAE = round(MAE), rolling_MAPE = round(MAPE, 2),
            baseline_rolling_MAE = round(base_mae), mae_change_vs_baseline_pct = round(100 * (MAE / base_mae - 1), 1),
            beats_baseline = model != "Seasonal naive" & MAE < base_mae)
hold_best <- hold_scores %>% group_by(target) %>% slice_min(MAE, n = 1) %>% ungroup() %>% select(target, holdout_best_model = model)
panel_best <- panel_sc %>% group_by(target) %>% slice_min(MAE, n = 1) %>% ungroup() %>% select(target, complete_panel_best_model = model)
sel <- sel %>% left_join(hold_best, by = "target") %>% left_join(panel_best, by = "target") %>%
  mutate(holdout_agrees = holdout_best_model == selected_model, complete_panel_agrees = complete_panel_best_model == selected_model)
write_csv(sel, P$selected_csv)

cat("\n---- Model comparison ----\n"); print(cmp, n = Inf, width = Inf)
cat("\n---- Selection (rule: lowest rolling-origin MAE) ----\n"); print(sel, width = Inf)
cat("\n---- Rolling MAPE by horizon ----\n"); print(by_h %>% select(-MAE) %>% pivot_wider(names_from = horizon, values_from = MAPE, names_prefix = "h"), width = Inf)

# ---- Charts ------------------------------------------------------------------
cmp_plot <- bind_rows(hold_scores, roll_sc) %>% mutate(model = factor(model, MODEL_NAMES))
p_cmp <- ggplot(cmp_plot, aes(model, MAPE, fill = model)) + geom_col(width = .65) +
  geom_text(aes(label = sprintf("%.1f%%", MAPE)), vjust = -.4, size = 3.4) +
  facet_grid(target ~ evaluation) + scale_fill_manual(values = MODEL_COL, guide = "none") +
  scale_y_continuous(expand = expansion(mult = c(0, .15))) +
  labs(title = "Forecast error by model (MAPE, lower is better)",
       subtitle = "Left: final-6-month holdout. Right: rolling origin, 10 forecast origins x 3 horizons.",
       x = NULL, y = "MAPE (%)", caption = CAPTION) + theme_proj()
save_plot(p_cmp, "model_comparison.png", h = 6.2)

hp <- holdout %>% mutate(model = factor(model, MODEL_NAMES))
hist_df <- monthly %>% transmute(period, Attendances = attendances, Admissions = admissions) %>% pivot_longer(-period, names_to = "target", values_to = "actual")
act_df <- hist_df %>% semi_join(holdout %>% distinct(period, target), by = c("period", "target"))
p_av <- ggplot() +
  geom_line(data = hist_df, aes(period, actual), colour = "grey55", linewidth = .8) +
  geom_line(data = hp, aes(period, forecast, colour = model), linewidth = 1, linetype = "dashed") +
  geom_point(data = hp, aes(period, forecast, colour = model), size = 1.6) +
  geom_line(data = act_df, aes(period, actual), colour = COL["actual"], linewidth = 1.3) +
  facet_wrap(~target, ncol = 1, scales = "free_y") + scale_colour_manual(values = MODEL_COL) +
  scale_y_continuous(labels = label_number(scale_cut = cut_short_scale())) +
  scale_x_date(date_breaks = "6 months", date_labels = "%b %Y") +
  labs(title = "Actual vs predicted: final 6-month holdout (Oct 2018 - Mar 2019)",
       subtitle = "Black = actual holdout months; dashed lines = forecasts made from data up to Sep 2018 only",
       x = NULL, y = NULL, colour = "Model", caption = CAPTION) + theme_proj()
save_plot(p_av, "actual_vs_predicted.png", h = 8)
