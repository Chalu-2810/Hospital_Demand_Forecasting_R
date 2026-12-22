# ============================================================
# Lightweight Shiny dashboard - reads ONLY the CSV outputs of the pipeline
# (run run_project.R first). Launch from the project root:
#   shiny::runApp("dashboard")
# ============================================================
library(shiny); library(tidyverse); library(scales)

find_root <- function() { d <- normalizePath(getwd()); for (i in 1:3) { if (file.exists(file.path(d, "run_project.R"))) return(d); d <- dirname(d) }; stop("Project root not found") }
ROOT <- find_root()
rd <- function(f) { p <- file.path(ROOT, f); if (!file.exists(p)) stop("Missing ", f, " - run run_project.R first"); readr::read_csv(p, show_col_types = FALSE) }

monthly <- rd("data/monthly_totals.csv"); cmp <- rd("outputs/model_comparison.csv"); sel <- rd("outputs/selected_models.csv")
fc <- bind_rows(rd("outputs/attendance_forecast.csv"), rd("outputs/admissions_forecast.csv"))
hold <- rd("outputs/holdout_forecasts.csv"); dq <- rd("outputs/data_quality_report.csv")
MODEL_COL <- c("Seasonal naive" = "#E69F00", "ETS" = "#0072B2", "ARIMA" = "#009E73")
long <- monthly %>% transmute(period, Attendances = attendances, Admissions = admissions, Breaches = breaches) %>%
  pivot_longer(-period, names_to = "measure", values_to = "value")

kpi <- function(label, value, sub = NULL) div(style = "background:#f4f7fa;border-radius:8px;padding:10px 14px;margin-bottom:10px;",
  div(style = "color:#52606d;font-size:12px;", label), div(style = "font-size:22px;font-weight:600;", value), if (!is.null(sub)) div(style = "color:#52606d;font-size:11px;", sub))

ui <- fluidPage(
  titlePanel("Hospital Demand Forecasting - NHS England A&E (Apr 2016 - Mar 2019)"),
  tabsetPanel(
    tabPanel("Trends & KPIs", br(),
      fluidRow(column(3, uiOutput("kpis")),
               column(9, selectInput("measure", "Measure", c("Attendances", "Admissions", "Breaches")), plotOutput("trend", height = 340))),
      p(style = "color:#52606d;font-size:12px;", "Totals are summed across all reporting organisations; the number of reporting organisations varies by month (226-237).")),
    tabPanel("Model comparison", br(),
      fluidRow(column(4, selectInput("target", "Series", c("Attendances", "Admissions")),
                      selectInput("eval", "Evaluation", unique(cmp$evaluation))),
               column(8, plotOutput("cmp", height = 300))),
      tableOutput("cmp_tbl"), h4("Selected model (rule: lowest rolling-origin MAE)"), tableOutput("sel_tbl"),
      p(style = "color:#52606d;font-size:12px;", "MAPE/MAE/RMSE: lower is better. Bias = forecast minus actual (negative = under-forecast). Holdout = 6 months; rolling origin = 30 forecasts.")),
    tabPanel("Forecast", br(),
      fluidRow(column(3, selectInput("ftarget", "Series", c("Attendances", "Admissions")),
                      radioButtons("band", "Interval type", c("Model-based" = "model", "Out-of-sample error based (wider)" = "oos")),
                      checkboxInput("show95", "Show 95% interval", TRUE)),
               column(9, plotOutput("fc", height = 380))),
      tableOutput("fc_tbl"),
      p(style = "color:#52606d;font-size:12px;", "Rolling-origin checks showed model-based 80% intervals contain fewer than 80% of actuals; the out-of-sample-error band is a more cautious alternative.")),
    tabPanel("Data quality", br(), tableOutput("dq"))))

server <- function(input, output, session) {
  output$kpis <- renderUI({
    last12 <- tail(monthly, 12); prev12 <- monthly[13:24, ]
    tagList(kpi("Attendances, latest 12 months", comma(sum(last12$attendances)), sprintf("%+.1f%% vs previous 12 months", 100 * (sum(last12$attendances) / sum(prev12$attendances) - 1))),
            kpi("Admissions, latest 12 months", comma(sum(last12$admissions)), sprintf("%+.1f%% vs previous 12 months", 100 * (sum(last12$admissions) / sum(prev12$admissions) - 1))),
            kpi("4-hour breach rate, latest month", sprintf("%.1f%%", tail(monthly$breach_rate_pct, 1)), paste("peak:", sprintf("%.1f%%", max(monthly$breach_rate_pct)), format(monthly$period[which.max(monthly$breach_rate_pct)], "%b %Y"))),
            kpi("Admissions per 100 attendances", sprintf("%.1f", tail(monthly$admission_rate_pct, 1)), "latest month, all department types"))
  })
  output$trend <- renderPlot({
    d <- filter(long, measure == input$measure)
    ggplot(d, aes(period, value)) + geom_line(colour = "#0072B2", linewidth = 1) + geom_point(colour = "#0072B2") +
      geom_smooth(method = "lm", se = FALSE, colour = "#D55E00", linetype = "dashed", formula = y ~ x) +
      scale_y_continuous(labels = label_number(scale_cut = cut_short_scale()), limits = c(0, NA)) +
      labs(x = NULL, y = input$measure, title = paste("Monthly", tolower(input$measure))) + theme_minimal(base_size = 13)
  })
  output$cmp <- renderPlot({
    d <- cmp %>% filter(target == input$target, evaluation == input$eval) %>% mutate(model = factor(model, names(MODEL_COL)))
    ggplot(d, aes(model, MAPE, fill = model)) + geom_col(width = .6) + geom_text(aes(label = sprintf("%.2f%%", MAPE)), vjust = -.4) +
      scale_fill_manual(values = MODEL_COL, guide = "none") + scale_y_continuous(expand = expansion(mult = c(0, .15))) +
      labs(x = NULL, y = "MAPE (%)", title = paste(input$target, "-", input$eval)) + theme_minimal(base_size = 13)
  })
  output$cmp_tbl <- renderTable(cmp %>% filter(target == input$target, evaluation == input$eval) %>% select(model, MAE, RMSE, MAPE, Bias, coverage80, coverage95))
  output$sel_tbl <- renderTable(sel %>% select(target, selected_model, rolling_MAE, baseline_rolling_MAE, mae_change_vs_baseline_pct, holdout_agrees, complete_panel_agrees))
  output$fc <- renderPlot({
    f <- filter(fc, target == input$ftarget); h <- filter(long, measure == input$ftarget, period >= as.Date("2017-04-01"))
    lo80 <- if (input$band == "model") f$lo80 else f$lo80_oos_error; hi80 <- if (input$band == "model") f$hi80 else f$hi80_oos_error
    lo95 <- if (input$band == "model") f$lo95 else f$lo95_oos_error; hi95 <- if (input$band == "model") f$hi95 else f$hi95_oos_error
    r <- tibble(period = f$period, forecast = f$forecast, lo80, hi80, lo95, hi95)
    p <- ggplot() + geom_line(data = h, aes(period, value), linewidth = 1, colour = "#222222")
    if (input$show95) p <- p + geom_ribbon(data = r, aes(period, ymin = lo95, ymax = hi95), fill = "#CFE3F2")
    p + geom_ribbon(data = r, aes(period, ymin = lo80, ymax = hi80), fill = "#7FB3DA") +
      geom_line(data = r, aes(period, forecast), colour = "#0072B2", linewidth = 1.1, linetype = "dashed") + geom_point(data = r, aes(period, forecast), colour = "#0072B2", size = 3) +
      scale_y_continuous(labels = label_number(scale_cut = cut_short_scale())) + labs(x = NULL, y = input$ftarget, title = paste("Forecast:", input$ftarget)) + theme_minimal(base_size = 13)
  })
  output$fc_tbl <- renderTable(fc %>% filter(target == input$ftarget) %>% transmute(Month = format(period, "%b %Y"), Model = fitted_specification, Forecast = comma(forecast),
                                `80% low` = comma(lo80), `80% high` = comma(hi80), `95% low` = comma(lo95), `95% high` = comma(hi95), `vs same month last year` = sprintf("%+.1f%%", change_vs_last_year_pct)))
  output$dq <- renderTable(dq)
}
shinyApp(ui, server)
