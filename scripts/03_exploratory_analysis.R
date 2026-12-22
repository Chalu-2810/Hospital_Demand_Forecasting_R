# ============================================================
# 03_exploratory_analysis.R  -  EDA charts (saved to plots/) and a numeric summary
# ============================================================
source("scripts/00_setup.R")
message("== 03 Exploratory analysis ==")

cleaned <- read_csv(P$clean_csv, show_col_types = FALSE,
                    col_types = cols(org_code = col_character(), type = col_character(), .default = col_guess()))
monthly <- read_monthly()
monthly <- monthly %>% mutate(fy = paste0(ifelse(month(period) >= 4, year(period), year(period) - 1), "/",
                                          substr(ifelse(month(period) >= 4, year(period) + 1, year(period)), 3, 4)),
                              mon = factor(month(period, label = TRUE, abbr = TRUE),
                                           levels = month.abb[c(4:12, 1:3)]))
xscale <- scale_x_date(breaks = seq(as.Date("2016-04-01"), as.Date("2019-04-01"), by = "6 months"),
                       limits = as.Date(c("2016-03-01", "2019-04-15")), date_labels = "%b\n%Y")
trend_line <- geom_smooth(method = "lm", se = FALSE, colour = COL["red"], linetype = "dashed", linewidth = .8, formula = y ~ x)

# ---- 1. Monthly attendances ------------------------------------
p1 <- ggplot(monthly, aes(period, attendances)) +
  geom_line(colour = COL["blue"], linewidth = 1) + geom_point(colour = COL["blue"], size = 1.8) + trend_line +
  xscale + scale_y_continuous(labels = label_number(scale = 1e-6, suffix = " M"), limits = c(0, NA)) +
  labs(title = "Monthly A&E attendances, all reporting NHS organisations",
       subtitle = "Dashed line = linear trend (Apr 2016 - Mar 2019)", x = NULL, y = "Attendances", caption = CAPTION) + theme_proj()
save_plot(p1, "demand_trend.png")

# ---- 2. Monthly admissions ---------------------------------------
p2 <- ggplot(monthly, aes(period, admissions)) +
  geom_line(colour = COL["green"], linewidth = 1) + geom_point(colour = COL["green"], size = 1.8) + trend_line +
  xscale + scale_y_continuous(labels = label_number(scale = 1e-3, suffix = " k"), limits = c(0, NA)) +
  labs(title = "Monthly emergency admissions via A&E",
       subtitle = "Dashed line = linear trend. Admissions are recorded almost entirely for Type 1 departments.",
       x = NULL, y = "Admissions", caption = CAPTION) + theme_proj()
save_plot(p2, "admissions_trend.png")

# ---- 3. Waiting-time breaches -------------------------------------
p3a <- ggplot(monthly, aes(period, breaches)) + geom_col(fill = COL["red"], alpha = .85, width = 22) + xscale +
  scale_y_continuous(labels = label_number(scale = 1e-3, suffix = " k")) +
  labs(title = "4-hour waiting-time breaches", x = NULL, y = "Breaches") + theme_proj()
p3b <- ggplot(monthly, aes(period, breach_rate_pct)) + geom_line(colour = COL["red"], linewidth = 1) + geom_point(colour = COL["red"]) + xscale +
  scale_y_continuous(labels = label_percent(scale = 1), limits = c(0, NA)) +
  labs(title = "Breaches as % of attendances", x = NULL, y = "Breach rate", caption = CAPTION) + theme_proj()
ggsave("plots/breaches_trend.png", gridExtra::arrangeGrob(p3a, p3b, ncol = 1), width = 10, height = 8, dpi = 300, bg = "white")
message("  saved plots/breaches_trend.png")

# ---- 4. Department-type demand --------------------------------------
dept_m <- cleaned %>% mutate(type = recode(type, "1" = "Type 1 (major A&E)", "2" = "Type 2 (single-specialty)", "other" = "Other (minor injury / walk-in)")) %>%
  group_by(period, type) %>% summarise(attendances = sum(attendances), .groups = "drop")
p4 <- ggplot(dept_m, aes(period, attendances, fill = type)) + geom_area(alpha = .9, colour = "white", linewidth = .2) + xscale +
  scale_fill_manual(values = unname(COL[c("blue", "orange", "green")])) +
  scale_y_continuous(labels = label_number(scale = 1e-6, suffix = " M")) +
  labs(title = "Monthly attendances by department type", x = NULL, y = "Attendances", fill = NULL, caption = CAPTION) + theme_proj()
save_plot(p4, "department_demand.png")

# ---- 5. Provider-wise demand (top 10) ----------------------------------
prov <- read_csv("outputs/provider_summary.csv", show_col_types = FALSE) %>% slice_max(attendances, n = 10) %>%
  mutate(org_code = fct_reorder(org_code, attendances))
p5 <- ggplot(prov, aes(attendances, org_code)) + geom_col(fill = COL["blue"]) +
  geom_text(aes(label = comma(attendances)), hjust = -.1, size = 3.3) +
  scale_x_continuous(labels = label_number(scale = 1e-3, suffix = " k"), expand = expansion(mult = c(0, .18))) +
  labs(title = "Ten highest-volume providers, total attendances Apr 2016 - Mar 2019",
       subtitle = "Provider codes are anonymised organisation codes; months reported vary by provider",
       x = "Attendances (all types, summed over the period)", y = NULL, caption = CAPTION) + theme_proj()
save_plot(p5, "provider_demand.png", h = 5.4)

# ---- 6. Year-over-year comparison ---------------------------------------
fy_cols <- setNames(unname(COL[c("grey", "blue", "red")]), sort(unique(monthly$fy)))
p6 <- ggplot(monthly, aes(mon, attendances, colour = fy, group = fy)) + geom_line(linewidth = 1.1) + geom_point(size = 1.8) +
  scale_colour_manual(values = fy_cols) +
  scale_y_continuous(labels = label_number(scale = 1e-6, suffix = " M"), limits = c(1.6e6, NA)) +
  labs(title = "Year-over-year attendances by month (financial year Apr-Mar)",
       subtitle = "Compare the same month across years; the y-axis starts at 1.6 M to make differences visible",
       x = NULL, y = "Attendances", colour = "Financial year", caption = CAPTION) + theme_proj()
save_plot(p6, "yoy_comparison.png")

yoy <- monthly %>% group_by(fy) %>% summarise(months = n(), attendances = sum(attendances), admissions = sum(admissions), .groups = "drop") %>%
  mutate(att_growth_pct = 100 * (attendances / lag(attendances) - 1), adm_growth_pct = 100 * (admissions / lag(admissions) - 1))

# ---- 7. Attendance and admission trends (indexed) ---------------------------
idx <- monthly %>% transmute(period, Attendances = 100 * attendances / first(attendances), Admissions = 100 * admissions / first(admissions)) %>%
  pivot_longer(-period, names_to = "measure", values_to = "index")
p7 <- ggplot(idx, aes(period, index, colour = measure)) + geom_hline(yintercept = 100, colour = "grey70") + geom_line(linewidth = 1.1) +
  scale_colour_manual(values = c(Attendances = unname(COL["blue"]), Admissions = unname(COL["green"]))) + xscale +
  labs(title = "Attendances vs admissions, indexed (April 2016 = 100)",
       subtitle = "Indexing puts the two measures on one scale without a dual axis", x = NULL, y = "Index", colour = NULL, caption = CAPTION) + theme_proj()
save_plot(p7, "attendance_admission_trends.png")

# ---- 8. Correlation attendance vs admissions ---------------------------------
r_month <- cor(monthly$attendances, monthly$admissions)
t1 <- cleaned %>% filter(type == "1")
r_t1 <- cor(log(t1$attendances), log(t1$admissions + 1))
p8a <- ggplot(monthly, aes(attendances, admissions)) + geom_point(colour = COL["blue"], size = 2.4) +
  geom_smooth(method = "lm", se = FALSE, colour = COL["red"], formula = y ~ x) +
  scale_x_continuous(labels = label_number(scale = 1e-6, suffix = " M")) + scale_y_continuous(labels = label_number(scale = 1e-3, suffix = " k")) +
  labs(title = "Monthly national totals", subtitle = sprintf("Pearson r = %.2f (n = %d months)", r_month, nrow(monthly)),
       x = "Attendances", y = "Admissions") + theme_proj()
p8b <- ggplot(t1, aes(attendances, admissions)) + geom_point(alpha = .25, size = .8, colour = COL["green"]) +
  geom_smooth(method = "lm", se = FALSE, colour = COL["red"], formula = y ~ x) +
  scale_x_log10(labels = comma) + scale_y_log10(labels = comma) +
  labs(title = "Type 1 department-months", subtitle = sprintf("Pearson r on log scale = %.2f (n = %s)", r_t1, comma(nrow(t1))),
       x = "Attendances (log scale)", y = "Admissions (log scale)") + theme_proj()
ggsave("plots/correlation_attendance_admissions.png", gridExtra::arrangeGrob(p8a, p8b, ncol = 2, bottom = grid::textGrob(CAPTION, x = .01, hjust = 0, gp = grid::gpar(col = "grey45", fontsize = 9))), width = 12, height = 5.4, dpi = 300, bg = "white")
message("  saved plots/correlation_attendance_admissions.png")

# ---- Numeric summary used later in the report --------------------------------
eda <- tibble(metric = c("Peak attendance month", "Peak attendances", "Lowest attendance month", "Lowest attendances",
                         "Peak breach-rate month", "Peak breach rate (%)", "Corr attendances~admissions (monthly)", "Corr log att~log adm (Type 1 org-months)",
                         "Attendance trend (per month, linear)", "Admissions trend (per month, linear)"),
              value = c(format(monthly$period[which.max(monthly$attendances)]), max(monthly$attendances),
                        format(monthly$period[which.min(monthly$attendances)]), min(monthly$attendances),
                        format(monthly$period[which.max(monthly$breach_rate_pct)]), round(max(monthly$breach_rate_pct), 2),
                        round(r_month, 3), round(r_t1, 3),
                        round(coef(lm(attendances ~ seq_len(nrow(monthly)), monthly))[2]), round(coef(lm(admissions ~ seq_len(nrow(monthly)), monthly))[2])))
write_csv(eda, "outputs/eda_summary.csv"); write_csv(yoy, "outputs/year_over_year.csv")
print(eda, n = Inf); print(yoy)
