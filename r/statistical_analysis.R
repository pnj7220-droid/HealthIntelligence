# Independent R replication of the Python models.
# Usage: Rscript r/statistical_analysis.R    (run from the project root)
# Needs: base R plus the survival and MASS packages (both ship with standard R installers).
suppressPackageStartupMessages({ library(survival); library(MASS) })

tests <- read.csv("data/dashboard_ready/statistics/test_level.csv")
geo   <- read.csv("data/dashboard_ready/powerbi/DimGeography.csv")
tests$date   <- as.Date(tests$CollectionDate)
tests$q      <- tests$DeprivationQuintile - 3
tests$age10  <- (tests$AgeYears - 45) / 10
doy          <- as.integer(format(tests$date, "%j"))
tests$cosine <- cos(2 * pi * (doy - 25) / 365.25)
tests$sine   <- sin(2 * pi * (doy - 25) / 365.25)
north        <- geo$AreaCode[geo$RegionName == "Northreach"]
tests$outbreak <- as.integer(tests$ConditionCode == "FLU" & tests$AreaCode %in% north &
                             tests$date >= as.Date("2025-05-04") & tests$date <= as.Date("2025-05-31"))

out <- list()
for (code in sort(unique(tests$ConditionCode))) {
  form <- if (code == "FLU") Positive ~ q + age10 + cosine + sine + outbreak else Positive ~ q + age10 + cosine + sine
  fit  <- glm(form, family = binomial, data = tests[tests$ConditionCode == code, ])
  out[[code]] <- data.frame(analysis = "Positivity by deprivation", term = code,
                            estimate = coef(fit)[["q"]], std_error = sqrt(vcov(fit)["q", "q"]))
}

ref <- read.csv("data/dashboard_ready/statistics/referral_survival.csv")
ref$site <- as.integer(ref$FacilityCode %in% c("F02", "F05", "F08"))
ref$post <- as.integer(as.Date(ref$ReferralDate) >= as.Date("2025-01-01"))
cox <- coxph(Surv(FollowUpDays, Linked) ~ site * post + strata(ConditionCode), data = ref, ties = "efron")
out$cox <- data.frame(analysis = "Navigation program", term = "hazard ratio, site by period",
                      estimate = coef(cox)[["site:post"]], std_error = sqrt(vcov(cox)["site:post", "site:post"]))
ph <- cox.zph(cox)$table["GLOBAL", "p"]

# Daily volume: negative binomial trend with weekday and season terms
day <- read.csv("data/dashboard_ready/statistics/daily_encounters.csv")
day$date <- as.Date(day$EncounterDate)
day$t    <- as.numeric(day$date - as.Date("2022-01-01")) / 365.25
day$dow  <- factor(as.POSIXlt(day$date)$wday)
d2 <- as.integer(format(day$date, "%j"))
day$cosine <- cos(2 * pi * d2 / 365.25); day$sine <- sin(2 * pi * d2 / 365.25)
nb <- suppressWarnings(glm.nb(Encounters ~ t + dow + cosine + sine, data = day))
out$nb <- data.frame(analysis = "Daily volume", term = "growth per year",
                     estimate = coef(nb)[["t"]], std_error = sqrt(vcov(nb)["t", "t"]))

res <- do.call(rbind, out)
res$exp_estimate <- exp(res$estimate)
num <- sapply(res, is.numeric); res[num] <- lapply(res[num], round, 5)
write.csv(res, "results/r_estimates.csv", row.names = FALSE, quote = TRUE)
print(res, row.names = FALSE)
cat(sprintf("Proportional hazards global test p = %.3f\n", ph))

# Chart: observed linkage curves, navigation sites, before and after launch
png("results/navigation_linkage_curves.png", width = 1500, height = 950, res = 170)
par(mar = c(4.5, 4.8, 3.2, 1), family = "sans", las = 1)
km <- survfit(Surv(FollowUpDays, Linked) ~ post, data = ref[ref$site == 1, ])
plot(km, fun = "event", col = c("#8A9BA8", "#0B6E69"), lwd = 3, xlab = "Days since referral",
     ylab = "Linked to care", xlim = c(0, 120), ylim = c(0, 1), yaxt = "n", bty = "l")
axis(2, at = seq(0, 1, .25), labels = paste0(seq(0, 100, 25), "%"))
title("Linkage was faster after navigation began (synthetic data)", adj = 0, cex.main = 1.05)
legend("bottomright", c("Referred before January 2025", "Referred from January 2025"),
       col = c("#8A9BA8", "#0B6E69"), lwd = 3, bty = "n")
invisible(dev.off())
