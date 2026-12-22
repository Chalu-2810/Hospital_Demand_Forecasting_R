# ============================================================
# run_project.R - run the whole pipeline in order
#   From RStudio:   open the project, then  source("run_project.R")
#   From a shell:   Rscript run_project.R            (add --no-reports to skip the reports)
# ============================================================
args <- commandArgs(trailingOnly = TRUE)
# Work from the folder containing this file
this_file <- tryCatch(normalizePath(sys.frame(1)$ofile), error = function(e) NA)
if (is.na(this_file)) { a <- grep("^--file=", commandArgs(), value = TRUE); if (length(a)) this_file <- normalizePath(sub("^--file=", "", a)) }
if (!is.na(this_file)) setwd(dirname(this_file))
stopifnot("Run from the project folder (run_project.R not found)" = file.exists("run_project.R"))

start <- Sys.time()
steps <- c("scripts/01_data_loading.R", "scripts/02_data_cleaning.R", "scripts/03_exploratory_analysis.R",
           "scripts/04_time_series_analysis.R", "scripts/05_forecasting_models.R",
           "scripts/06_model_evaluation.R", "scripts/07_future_forecast.R")
for (s in steps) {
  message("\n>>> ", s)
  t0 <- Sys.time()
  source(s, local = new.env())
  message(sprintf("    done in %.1f s", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
}

# ---- Reports --------------------------------------------------
if (!"--no-reports" %in% args) {
  message("\n>>> Rendering reports")
  rmarkdown::render("reports/Hospital_Demand_Forecasting_Report.Rmd", knit_root_dir = getwd(), quiet = TRUE)
  rmarkdown::render("reports/Hospital_Demand_Planning_Memo.Rmd", knit_root_dir = getwd(),
                    output_file = "Hospital_Demand_Planning_Memo.html", quiet = TRUE)
  # The memo PDF is made from the memo HTML with headless Chromium (python + playwright).
  # If that is not available, open reports/Hospital_Demand_Planning_Memo.html in a browser and "Print to PDF" (A4).
  ok <- tryCatch(system2("python3", "scripts/make_memo_pdf.py", stdout = TRUE, stderr = TRUE), error = function(e) NULL)
  if (is.null(ok) || !file.exists("reports/Hospital_Demand_Planning_Memo.pdf"))
    message("NOTE: memo PDF not created automatically. Open reports/Hospital_Demand_Planning_Memo.html and print to PDF.")
}

# ---- Verify outputs --------------------------------------------
expected <- c("data/ae_attendances_raw.csv", "data/ae_attendances_cleaned.csv",
              "outputs/model_comparison.csv", "outputs/attendance_forecast.csv", "outputs/admissions_forecast.csv", "outputs/data_quality_report.csv",
              "plots/demand_trend.png", "plots/admissions_trend.png", "plots/seasonal_decomposition.png", "plots/model_comparison.png", "plots/future_forecast.png",
              "reports/Hospital_Demand_Forecasting_Report.html", "dashboard/app.R")
if (!"--no-reports" %in% args) expected <- c(expected, "reports/Hospital_Demand_Planning_Memo.pdf")
missing <- expected[!file.exists(expected)]
message("\n", if (length(missing)) paste("MISSING OUTPUTS:", paste(missing, collapse = ", ")) else "All expected outputs exist.")
message(sprintf("Total time: %.1f s. Launch the dashboard with: shiny::runApp('dashboard')", as.numeric(difftime(Sys.time(), start, units = "secs"))))
if (length(missing)) quit(status = 1)
