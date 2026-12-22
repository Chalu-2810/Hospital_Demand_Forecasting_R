# ============================================================
# 02_data_cleaning.R
# Quality checks, a cleaned analysis dataset, monthly aggregation.
# Principle: NOTHING is silently removed or invented. Suspicious rows are FLAGGED
# and kept; every check is written to outputs/data_quality_report.csv.
# ============================================================
source("scripts/00_setup.R")
message("== 02 Data cleaning ==")

stopifnot(file.exists(P$raw_csv))
raw <- read_csv(P$raw_csv, show_col_types = FALSE,
                col_types = cols(period = col_character(), org_code = col_character(),
                                 type = col_character(), .default = col_double()))
if (HAS_JANITOR) raw <- janitor::clean_names(raw)

# ---- 1. Types and dates ---------------------------------------
ae <- raw %>%
  mutate(period = ymd(period),
         type   = factor(type, levels = c("1", "2", "other")),
         org_code = as.character(org_code))
stopifnot(!anyNA(ae$period), all(day(ae$period) == 1))      # all dates parsed, month-start

# ---- 2. Checks (each becomes a row in the quality report) -------
dq <- list()
add <- function(check, result, detail = "") dq[[length(dq) + 1]] <<- tibble(check = check, result = as.character(result), detail = detail)

add("Rows", nrow(ae)); add("Columns", ncol(ae))
add("Period range", paste(format(min(ae$period)), "to", format(max(ae$period))), "expected Apr 2016 - Mar 2019")
add("Distinct months", n_distinct(ae$period), "expected 36")
add("Distinct organisations", n_distinct(ae$org_code))
for (v in c("period", "org_code", "type", "attendances", "breaches", "admissions"))
  add(paste("Missing values:", v), sum(is.na(ae[[v]])))
add("Exact duplicate rows", sum(duplicated(ae)))
add("Duplicate period x org x type keys", sum(duplicated(ae[, c("period", "org_code", "type")])),
    "a key should appear once")
add("Negative values", sum(ae$attendances < 0 | ae$breaches < 0 | ae$admissions < 0))
add("Rows with zero attendances", sum(ae$attendances == 0))
add("Rows with admissions > attendances", sum(ae$admissions > ae$attendances),
    "logically implausible; flagged, kept")
add("Rows with breaches > attendances", sum(ae$breaches > ae$attendances))
for (t in levels(ae$type)) {
  d <- filter(ae, type == t)
  add(paste0("Type ", t, ": rows with zero admissions"), sum(d$admissions == 0),
      paste0("of ", nrow(d), " rows"))
}

# ---- 3. Flags (rows are kept) -----------------------------------
# Outlier rule: within each organisation x type series, flag a month whose log(attendances)
# is more than 4 robust SDs (MAD) from that series' median. Needs >= 12 months.
ae <- ae %>%
  group_by(org_code, type) %>%
  mutate(n_months = n(),
         z_robust = if (n() >= 12) {
           l <- log(attendances); (l - median(l)) / (1.4826 * mad(l, constant = 1) + 1e-9)
         } else NA_real_) %>%
  ungroup() %>%
  mutate(flag_adm_gt_att = admissions > attendances,
         flag_outlier    = !is.na(z_robust) & abs(z_robust) > 4,
         flag_short_series = n_months < 12)
add("Flagged: statistical outliers (|robust z| > 4)", sum(ae$flag_outlier), "kept in data")
add("Flagged: series shorter than 12 months", sum(ae$flag_short_series), "rows kept; excluded from outlier test only")
add("Organisation x type series", n_distinct(paste(ae$org_code, ae$type)))
add("Series observed in all 36 months", ae %>% distinct(org_code, type, n_months) %>% filter(n_months == 36) %>% nrow())

# ---- 4. Panel balance (important limitation) ---------------------
by_month <- ae %>% group_by(period) %>%
  summarise(rows = n(), orgs = n_distinct(org_code), .groups = "drop")
add("Orgs reporting per month: min / max", paste(min(by_month$orgs), "/", max(by_month$orgs)),
    "unbalanced panel: totals mix real demand change with reporting-population change")
add("Rows per month: min / max", paste(min(by_month$rows), "/", max(by_month$rows)))

# ---- 5. Cleaned dataset (same rows + flags; nothing dropped) -------
cleaned <- ae %>% select(-n_months, -z_robust)
write_csv(cleaned, P$clean_csv)
add("Rows in cleaned dataset", nrow(cleaned), "equals raw rows: no observations removed")
stopifnot(nrow(cleaned) == nrow(raw))

# ---- 6. Monthly aggregation --------------------------------------
monthly <- cleaned %>%
  group_by(period) %>%
  summarise(attendances = sum(attendances), admissions = sum(admissions),
            breaches = sum(breaches), n_orgs = n_distinct(org_code), n_rows = n(), .groups = "drop") %>%
  mutate(breach_rate_pct = 100 * breaches / attendances,
         admission_rate_pct = 100 * admissions / attendances)
write_csv(monthly, P$monthly_csv)

# Sensitivity series: only organisation x type series present in all 36 months
full_series <- cleaned %>% count(org_code, type) %>% filter(n == 36) %>% select(org_code, type)
monthly_panel <- cleaned %>% semi_join(full_series, by = c("org_code", "type")) %>%
  group_by(period) %>%
  summarise(attendances = sum(attendances), admissions = sum(admissions),
            breaches = sum(breaches), n_orgs = n_distinct(org_code), n_rows = n(), .groups = "drop")
write_csv(monthly_panel, P$panel_csv)
add("Complete-panel series used for sensitivity check", nrow(full_series))
add("Monthly series written", paste0(nrow(monthly), " months"), "all-organisation totals (primary) and complete-panel totals (sensitivity)")

# ---- 7. Provider-level and department-type tables ------------------
provider <- cleaned %>% group_by(org_code) %>%
  summarise(attendances = sum(attendances), admissions = sum(admissions),
            breaches = sum(breaches), months = n_distinct(period), .groups = "drop") %>%
  arrange(desc(attendances))
write_csv(provider, "outputs/provider_summary.csv")
dept <- cleaned %>% group_by(type) %>%
  summarise(attendances = sum(attendances), admissions = sum(admissions),
            breaches = sum(breaches), .groups = "drop") %>%
  mutate(share_attendances_pct = 100 * attendances / sum(attendances),
         breach_rate_pct = 100 * breaches / attendances)
write_csv(dept, "outputs/department_type_summary.csv")

dq_report <- bind_rows(dq)
write_csv(dq_report, P$dq_csv)
print(dq_report, n = Inf, width = Inf)
message("\nWritten: ", P$clean_csv, ", ", P$monthly_csv, ", ", P$dq_csv)
