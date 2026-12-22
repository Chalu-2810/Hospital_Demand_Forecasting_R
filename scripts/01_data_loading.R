# ============================================================
# 01_data_loading.R
# Obtain the REAL NHS England A&E dataset, inspect it, and save an
# untouched raw CSV copy.
#
# Source order:
#   1. NHSRdatasets::ae_attendances  (if the package is installed)
#   2. data/ae_attendances.rda       (the same object, shipped in this project;
#                                     downloaded from the NHSRdatasets GitHub repo)
# ============================================================
source("scripts/00_setup.R")
message("== 01 Data loading ==")

if (requireNamespace("NHSRdatasets", quietly = TRUE)) {
  data("ae_attendances", package = "NHSRdatasets", envir = environment())
  SOURCE_USED <- "NHSRdatasets package"
} else if (file.exists(P$rda)) {
  load(P$rda)                                  # creates object `ae_attendances`
  SOURCE_USED <- "data/ae_attendances.rda (copy of the NHSRdatasets object)"
} else {
  stop("Install NHSRdatasets (install.packages('NHSRdatasets')) or place ",
       "ae_attendances.rda in data/. See README.")
}
message("Loaded from: ", SOURCE_USED)

ae <- as_tibble(ae_attendances)

# ---- Inspect (look only - nothing is changed) ------------------
message("\nDimensions: ", nrow(ae), " rows x ", ncol(ae), " columns")
glimpse(ae)
message("\nSummary:");                   print(summary(ae))
message("\nMissing values per column:"); print(colSums(is.na(ae)))
message("\nPeriod range: ", format(min(ae$period)), " to ", format(max(ae$period)))
message("Distinct organisations: ", n_distinct(ae$org_code))
message("\nRows per department type:");  print(count(ae, type))

# ---- Validate the expected schema ------------------------------
expected <- c("period", "org_code", "type", "attendances", "breaches", "admissions")
stopifnot("Unexpected columns" = identical(names(ae), expected))

# ---- Save the raw copy exactly as loaded -----------------------
# (type is written as text: 1, 2, other)
write_csv(mutate(ae, org_code = as.character(org_code), type = as.character(type)), P$raw_csv)
message("\nRaw dataset written to ", P$raw_csv)
writeLines(SOURCE_USED, "outputs/data_source_used.txt")
