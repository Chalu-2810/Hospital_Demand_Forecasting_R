# ============================================================
# 00_model_functions.R - the three forecasting models, defined ONCE and reused by
# scripts 05 (holdout fits), 06 (evaluation) and 07 (final forecast).
#   Seasonal naive : forecast = value from the same month one year earlier
#   ETS            : exponential smoothing state-space model, form chosen by AICc
#   ARIMA          : auto.arima (full search, no stepwise shortcut), form chosen by AICc
# ============================================================
MODEL_NAMES <- c("Seasonal naive", "ETS", "ARIMA")
LEVELS <- c(80, 95)

fit_forecast <- function(y, h, model) {
  fc <- switch(model,
    "Seasonal naive" = forecast::snaive(y, h = h, level = LEVELS),
    "ETS"   = forecast::forecast(forecast::ets(y, model = "ZZZ"), h = h, level = LEVELS),
    "ARIMA" = forecast::forecast(forecast::auto.arima(y, stepwise = FALSE, approximation = FALSE), h = h, level = LEVELS),
    stop("unknown model: ", model))
  fc
}

# Short human-readable description of the fitted model, e.g. "ETS(M,N,M)" or "ARIMA(0,1,1)(0,1,0)[12]"
model_label <- function(fc, model) {
  if (model == "Seasonal naive") return("Seasonal naive (same month last year)")
  if (model == "ETS") return(fc$method)
  as.character(fc$method)
}

# Tidy forecast object -> tibble with point forecast and 80/95% intervals
fc_tibble <- function(fc, dates) {
  tibble(period = dates, forecast = as.numeric(fc$mean),
         lo80 = as.numeric(fc$lower[, 1]), hi80 = as.numeric(fc$upper[, 1]),
         lo95 = as.numeric(fc$lower[, 2]), hi95 = as.numeric(fc$upper[, 2]))
}

# Safe wrapper: a failed fit returns NULL and a message, never a silent NA
safe_fit <- function(y, h, model) {
  tryCatch(fit_forecast(y, h, model),
           error = function(e) { message("  ! ", model, " failed: ", conditionMessage(e)); NULL })
}
