
# ============================================================
# requirements.R - Install project dependencies
# ============================================================

userlib <- file.path(
  Sys.getenv("LOCALAPPDATA"),
  "R", "win-library", "4.6"
)

dir.create(userlib, recursive = TRUE, showWarnings = FALSE)

# Use personal library first
.libPaths(c(userlib, .libPaths()))

required <- c(
  "tidyverse", "lubridate", "forecast", "tseries",
  "Metrics", "scales", "readr", "knitr",
  "rmarkdown", "shiny", "gridExtra"
)

optional <- c("NHSRdatasets", "janitor")

# Install required packages
missing_req <- setdiff(required, rownames(installed.packages()))

if (length(missing_req) > 0) {
  install.packages(
    missing_req,
    repos = "https://cloud.r-project.org",
    lib = userlib,
    dependencies = TRUE
  )
}

# Install optional packages
for (p in setdiff(optional, rownames(installed.packages()))) {
  tryCatch(
    install.packages(
      p,
      repos = "https://cloud.r-project.org",
      lib = userlib,
      dependencies = TRUE
    ),
    error = function(e) {
      message("Optional package ", p, " skipped: ", conditionMessage(e))
    }
  )
}

# Verify required packages
still_missing <- setdiff(required, rownames(installed.packages()))

if (length(still_missing) > 0) {
  stop(
    "Required packages missing: ",
    paste(still_missing, collapse = ", ")
  )
}

message("All required packages are installed!")
