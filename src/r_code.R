# 0. ЖҰМЫС БУМАСЫН ОРНАТУ ЖӘНЕ ҚАЖЕТТІ ПАКЕТТЕРДІ ЖҮКТЕУ
if (dir.exists("C:/Users/Zhani/Desktop")) {
  setwd("C:/Users/Zhani/Desktop")
}
cat("Ағымдағы жұмыс бумасы:", getwd(), "\n")

packages <- c("dplyr", "ggplot2", "sandwich", "lmtest", "car", "tseries", "gridExtra")
installed <- packages %in% rownames(installed.packages())
if (any(!installed)) install.packages(packages[!installed])

library(dplyr)
library(ggplot2)
library(splines)     # B-Spline (bs) үшін
library(sandwich)    # HAC (Newey-West) стандартты қателері үшін
library(lmtest)      # coeftest үшін
library(car)         # VIF мультиколлинеарлық тесті үшін
library(tseries)     # ADF стационарлық тесті үшін
library(gridExtra)   # Бірнеше графикті біріктіру үшін

# ==============================================================================
# 1. БІРІКТІРІЛГЕН БЖЗҚ + ТБИ ТОҚСАНДЫҚ ДЕРЕКТЕРІ (2016 Q1 – 2026 Q3, 43 тоқсан)
# ==============================================================================
raw_csv <- "
year,quarter,savings_end,contrib_opv_q,payouts_q,net_inv_q,cpi_index
2016,1,6059268514,156187656,60665138,139036271,104.3
2016,2,6222131439,162347410,35934112,128176800,101.9
2016,3,6496591757,167446977,33847949,165353258,101.2
2016,4,6685264840,180612971,39243094,39868876,101.9
2017,1,6838815221,171099638,77347945,51453040,102.6
2017,2,7135342103,177525547,43898609,154235163,101.6
2017,3,7538524971,177992960,40329329,256501494,100.7
2017,4,7780737939,194297296,49541987,88365996,102.2
2018,1,7974072799,188989537,72427817,66436847,102.0
2018,2,8444288283,198757205,28483981,290002620,101.2
2018,3,8891460901,199730015,29996224,267125112,100.5
2018,4,9377642167,221905359,37730463,293538427,101.5
2019,1,9639918914,208578585,54369165,96880423,101.6
2019,2,9992302009,234011120,53131736,160602441,101.4
2019,3,10420498952,239358942,46652784,224395409,100.7
2019,4,10800539394,264994426,56036689,159878235,101.6
2020,1,11679496675,249723648,45030906,661684053,102.2
2020,2,11786531803,250651634,37158262,-118402518,102.2
2020,3,12519402541,240385223,56322339,537169879,100.9
2020,4,12913475628,297476500,54917066,139393077,101.8
2021,1,12599073211,285144289,1029637278,358157283,102.1
2021,2,12767836826,317359546,680942424,395112274,102.3
2021,3,13088947514,315411821,417713110,334107137,102.1
2021,4,13070066258,366985544,754593568,270667102,101.8
2022,1,12979534184,364289782,886718103,295812608,103.1
2022,2,13384481885,408824865,97503226,42396797,106.2
2022,3,14104122263,407007533,92181901,378559706,104.2
2022,4,14663410141,468906250,105934950,165032314,104.7
2023,1,15399643605,463686211,97941272,336326348,103.5
2023,2,16074711211,513652439,111998956,234838118,102.5
2023,3,17224927075,503604245,195716818,798385219,101.7
2023,4,17864644645,585326171,185637593,197632193,102.2
2024,1,18846916059,557980093,192974135,569123576,102.6
2024,2,19876178206,603229778,264657809,640024235,101.7
2024,3,21004927231,605006259,402329816,867687679,101.6
2024,4,22538905615,681773504,463892134,1257944281,102.3
2025,1,22420062948,632935253,371443561,-445028019,103.5
2025,2,23540814080,668137741,411427146,801892010,103.5
2025,3,25134724781,646303388,585403324,1437970774,102.6
2025,4,25213615463,726181540,682779671,-63199768,102.4
2026,1,25874226930,676216928,360024710,262962826,102.8
2026,2,26913614438,719328675,572063665,818197823,102.3
2026,3,26870094002,704013236,470278050,-336179544,101.9
"

df_q <- read.csv(text = trimws(raw_csv)) %>%
  mutate(
    period                  = paste0(year, "-Q", quarter),
    inflation_q_pct         = cpi_index - 100,
    inv_return_q_pct        = (net_inv_q / lag(savings_end)) * 100,
    real_return_q_pct       = ((1 + inv_return_q_pct / 100) / (1 + inflation_q_pct / 100) - 1) * 100,
    savings_growth_pct      = (savings_end / lag(savings_end) - 1) * 100,
    real_savings_growth_pct = ((1 + savings_growth_pct / 100) / (1 + inflation_q_pct / 100) - 1) * 100,
    contrib_ratio_pct       = (contrib_opv_q / lag(savings_end)) * 100,
    payout_ratio_pct        = (payouts_q / lag(savings_end)) * 100
  )

# Регрессияға арналған 42 тоқсандық бақылау (2016 Q2 – 2026 Q3)
mod_df <- df_q %>%
  filter(!is.na(real_savings_growth_pct), !is.na(inv_return_q_pct))

cat("\nДеректер жүктелді! Бақылаулар саны N =", nrow(mod_df), "\n")

# ==============================================================================
# 2. СТАЦИОНАРЛЫҚ ТЕСТІ (ADF) ЖӘНЕ РЕГРЕССИЯЛЫҚ МОДЕЛЬДЕР
# ==============================================================================
cat("\n=== ADF СТАЦИОНАРЛЫҚ ТЕСТІ ===\n")
cols_adf <- c("savings_end", "inv_return_q_pct", "inflation_q_pct", "real_return_q_pct", "payout_ratio_pct")
for (col in cols_adf) {
  res <- suppressWarnings(adf.test(na.omit(df_q[[col]])))
  cat(sprintf("ADF %-20s: Dickey-Fuller = %7.3f, p-value = %.4f\n", col, res$statistic, res$p.value))
}

# 1-модель: Номиналды өсім (%)
model_nom <- lm(savings_growth_pct ~ inv_return_q_pct + inflation_q_pct + contrib_ratio_pct + payout_ratio_pct,
                data = mod_df)
cat("\n--- 1-МОДЕЛЬ: Номиналды өсім (%) [HAC Newey-West SE] ---\n")
print(coeftest(model_nom, vcov = NeweyWest(model_nom, lag = 2, prewhite = FALSE)))
cat(sprintf("R2 = %.4f | Adj R2 = %.4f | AIC = %.2f\n",
            summary(model_nom)$r.squared, summary(model_nom)$adj.r.squared, AIC(model_nom)))

# 2-модель: Нақты өсім (%)
model_real <- lm(real_savings_growth_pct ~ inv_return_q_pct + inflation_q_pct + contrib_ratio_pct + payout_ratio_pct,
                 data = mod_df)
cat("\n--- 2-МОДЕЛЬ: Нақты өсім (%) [HAC Newey-West SE] ---\n")
print(coeftest(model_real, vcov = NeweyWest(model_real, lag = 2, prewhite = FALSE)))
cat(sprintf("R2 = %.4f | Adj R2 = %.4f | AIC = %.2f\n",
            summary(model_real)$r.squared, summary(model_real)$adj.r.squared, AIC(model_real)))

# VIF мультиколлинеарлық диагностикасы
cat("\n--- VIF ДИАГНОСТИКАСЫ ---\n")
print(vif(model_real))

# 3-модель: Кубтық B-Spline және Сызықтық OLS-пен ANOVA салыстыруы
model_spline <- lm(real_savings_growth_pct ~ inv_return_q_pct + bs(inflation_q_pct, df = 4) +
                     contrib_ratio_pct + bs(payout_ratio_pct, df = 4),
                   data = mod_df)
cat("\n=== КУБТЫҚ B-SPLINE МОДЕЛІНІҢ НӘТИЖЕСІ ===\n")
print(summary(model_spline))

cat("\n=== ANOVA САЛЫСТЫРУЫ (Сызықтық OLS vs B-Spline) ===\n")
print(anova(model_real, model_spline))
cat(sprintf("AIC салыстыруы -> Сызықтық: %.2f | Сплайн: %.2f\n", AIC(model_real), AIC(model_spline)))

# ==============================================================================
# 3. ВИЗУАЛИЗАЦИЯ (4 ГРАФИК, 300 DPI)
# ==============================================================================
df_q$idx <- seq_len(nrow(df_q))
tick_breaks <- df_q$idx[seq(1, nrow(df_q), by = 4)]
tick_labels <- df_q$period[seq(1, nrow(df_q), by = 4)]

# 1-сурет: Номиналды vs Нақты табыстылық және Инфляция динамикасы
p1_top <- ggplot(df_q, aes(x = idx)) +
  geom_line(aes(y = inv_return_q_pct, color = "Номиналды инвест. табыстылық (%)"), linewidth = 1) +
  geom_point(aes(y = inv_return_q_pct, color = "Номиналды инвест. табыстылық (%)"), size = 1.8) +
  geom_line(aes(y = inflation_q_pct, color = "Тоқсандық инфляция (%)"), linewidth = 1, linetype = "dashed") +
  geom_point(aes(y = inflation_q_pct, color = "Тоқсандық инфляция (%)"), size = 1.8, shape = 15) +
  geom_hline(yintercept = 0, color = "black", linewidth = 0.4) +
  scale_color_manual(values = c("Номиналды инвест. табыстылық (%)" = "#1B365D",
                                "Тоқсандық инфляция (%)" = "#C53030")) +
  scale_x_continuous(breaks = tick_breaks, labels = tick_labels) +
  labs(title = "1-сурет. БЖЗҚ номиналды инвестициялық табыстылығы мен инфляция динамикасы (2016–2026 жж.)",
       x = NULL, y = "Пайыз (%)", color = NULL) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "top", plot.title = element_text(face = "bold"))

p1_bot <- ggplot(df_q %>% filter(!is.na(real_return_q_pct)),
                 aes(x = idx, y = real_return_q_pct, fill = real_return_q_pct >= 0)) +
  geom_col(alpha = 0.85) +
  geom_hline(yintercept = 0, color = "black", linewidth = 0.5) +
  scale_fill_manual(values = c("TRUE" = "#2F855A", "FALSE" = "#C53030"), guide = "none") +
  scale_x_continuous(breaks = tick_breaks, labels = tick_labels) +
  labs(title = "БЖЗҚ портфелінің нақты (инфляциядан тазартылған) тоқсандық табыстылығы (%)",
       x = "Есепті тоқсан", y = "Нақты табыстылық (%)") +
  theme_minimal(base_size = 11) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1), plot.title = element_text(face = "bold"))

g1 <- arrangeGrob(p1_top, p1_bot, ncol = 1)
ggsave("R_fig1_time_series_dynamics.png", g1, width = 12, height = 8, dpi = 300)

# 2-сурет: Негізгі факторлардың байланысы (Scatter + OLS сызығы)
s1 <- ggplot(mod_df, aes(x = inv_return_q_pct, y = real_savings_growth_pct)) +
  geom_point(color = "#1B365D", alpha = 0.75, size = 2.3) +
  geom_smooth(method = "lm", color = "#1A202C", fill = "gray75") +
  labs(title = "Жинақ өсімі vs Инвест. табыстылық", x = "Инвестициялық табыстылық (%)", y = "Жинақтардың нақты өсімі (%)") +
  theme_minimal(base_size = 10)

s2 <- ggplot(mod_df, aes(x = inflation_q_pct, y = real_savings_growth_pct)) +
  geom_point(color = "#C53030", alpha = 0.75, size = 2.3) +
  geom_smooth(method = "lm", color = "#1A202C", fill = "gray75") +
  labs(title = "Жинақ өсімі vs Инфляция", x = "Тоқсандық инфляция (%)", y = NULL) +
  theme_minimal(base_size = 10)

s3 <- ggplot(mod_df, aes(x = payout_ratio_pct, y = real_savings_growth_pct)) +
  geom_point(color = "#D69E2E", alpha = 0.75, size = 2.3) +
  geom_smooth(method = "lm", color = "#1A202C", fill = "gray75") +
  labs(title = "Жинақ өсімі vs Төлемдер үлесі", x = "Зейнетақы төлемдері үлесі (%)", y = NULL) +
  theme_minimal(base_size = 10)

g2 <- arrangeGrob(s1, s2, s3, ncol = 3,
                  top = "2-сурет. Негізгі факторлардың зейнетақы жинақтарының нақты өсіміне әсері (N=42)")
ggsave("R_fig2_scatter_relationships.png", g2, width = 14, height = 4.8, dpi = 300)

# 3-сурет: Базалық сызықтық OLS моделінің қалдықтар диагностикасы (3 панель)
diag_df <- data.frame(fitted = fitted(model_real), resid = residuals(model_real))

d1 <- ggplot(diag_df, aes(x = fitted, y = resid)) +
  geom_point(color = "#2C5282", alpha = 0.75, size = 2.2) +
  geom_hline(yintercept = 0, color = "#C53030", linetype = "dashed") +
  labs(title = "Residuals vs Fitted", x = "Болжанған мәндер (Fitted)", y = "Қалдықтар (Residuals)") +
  theme_minimal(base_size = 10)

d2 <- ggplot(diag_df, aes(sample = resid)) +
  stat_qq(color = "#2C5282", alpha = 0.75, size = 2.2) +
  stat_qq_line(color = "#C53030") +
  labs(title = "Normal Q-Q Plot", x = "Теориялық квантильдер", y = "Үлгі квантильдері") +
  theme_minimal(base_size = 10)

acf_obj <- acf(diag_df$resid, lag.max = 12, plot = FALSE)
acf_df <- data.frame(lag = acf_obj$lag[-1], acf = acf_obj$acf[-1])
ci_bound <- qnorm(0.975) / sqrt(nrow(diag_df))

d3 <- ggplot(acf_df, aes(x = lag, y = acf)) +
  geom_segment(aes(xend = lag, yend = 0), color = "#2C5282", linewidth = 1) +
  geom_point(color = "#2C5282", size = 2) +
  geom_hline(yintercept = c(-ci_bound, ci_bound), linetype = "dashed", color = "#C53030") +
  geom_hline(yintercept = 0, color = "black", linewidth = 0.4) +
  labs(title = "Қалдықтардың автокорреляциясы (ACF)", x = "Лаг", y = "ACF") +
  theme_minimal(base_size = 10)

g3 <- arrangeGrob(d1, d2, d3, ncol = 3,
                  top = "3-сурет. Базалық сызықтық OLS моделінің қалдықтар диагностикасы")
ggsave("R_fig3_ols_diagnostics.png", g3, width = 14, height = 4.5, dpi = 300)

# 4-сурет: Кубтық B-Spline vs Сызықтық OLS салыстыру графигі
inf_grid <- seq(min(mod_df$inflation_q_pct), max(mod_df$inflation_q_pct), length.out = 100)
pred_df <- data.frame(
  inv_return_q_pct = mean(mod_df$inv_return_q_pct),
  inflation_q_pct = inf_grid,
  contrib_ratio_pct = mean(mod_df$contrib_ratio_pct),
  payout_ratio_pct = mean(mod_df$payout_ratio_pct)
)

pred_sp <- predict(model_spline, newdata = pred_df, interval = "confidence", level = 0.95)
pred_ln <- predict(model_real, newdata = pred_df)

plot_sp_df <- data.frame(
  inf = inf_grid,
  fit_sp = pred_sp[, "fit"],
  lwr = pred_sp[, "lwr"],
  upr = pred_sp[, "upr"],
  fit_ln = pred_ln
)

p4 <- ggplot() +
  geom_point(data = mod_df, aes(x = inflation_q_pct, y = real_savings_growth_pct),
             color = "#2C5282", alpha = 0.65, size = 2.5) +
  geom_ribbon(data = plot_sp_df, aes(x = inf, ymin = lwr, ymax = upr),
              fill = "#C53030", alpha = 0.15) +
  geom_line(data = plot_sp_df, aes(x = inf, y = fit_sp, color = "Кубтық B-Spline (df=4)"), linewidth = 1.2) +
  geom_line(data = plot_sp_df, aes(x = inf, y = fit_ln, color = "Сызықтық OLS"),
            linewidth = 1, linetype = "dashed") +
  scale_color_manual(values = c("Кубтық B-Spline (df=4)" = "#C53030", "Сызықтық OLS" = "#1A202C")) +
  labs(title = "4-сурет. Инфляцияның зейнетақы жинақтарының нақты өсіміне әсері: B-Spline vs OLS",
       x = "Тоқсандық инфляция (%)", y = "Жинақтардың нақты өсім қарқыны (%)", color = NULL) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "top", plot.title = element_text(face = "bold"))

ggsave("R_fig4_spline_vs_linear.png", p4, width = 9.5, height = 5.2, dpi = 300)
cat("\nБАРЛЫҒЫ СӘТТІ ОРЫНДАЛДЫ! 4 график Desktop папкасына сақталды.\n")

grid::grid.draw(g1)  # 1-сурет
grid::grid.draw(g2)  # 2-сурет
grid::grid.draw(g3)  # 3-сурет
print(p4)      # 4-сурет


# 4. МОНТЕ-КАРЛО СТОХАСТИКАЛЫҚ СИМУЛЯЦИЯСЫ (10 000 СЦЕНАРИЙ, 2026 Q4 – 2029 Q3)
set.seed(42)
n_sim   <- 10000
horizon <- 12  # Алдағы 12 тоқсан (3 жыл)

# Тарихи инвестициялық табыстылық пен инфляцияның орташа векторы және ковариациясы
mu_vec  <- colMeans(mod_df[, c("inv_return_q_pct", "inflation_q_pct")])
cov_mat <- cov(mod_df[, c("inv_return_q_pct", "inflation_q_pct")])

# Соңғы 2023–2026 жж. тұрақты жарна және төлем коэффициенттері (2021 ж. біржолғы алуларсыз)
recent_df <- mod_df %>% filter(year >= 2023)
c_mean    <- mean(recent_df$contrib_ratio_pct)
p_mean    <- mean(recent_df$payout_ratio_pct)

# 2-модельдің (нақты өсім) коэффициенттері мен қалдықтардың стандартты қатесі
b <- coef(model_real)
sigma_eps <- summary(model_real)$sigma

# Бастапқы жинақ (2026 Q3, трлн теңгемен)
S0 <- tail(df_q$savings_end, 1) / 1e9
sim_sav <- matrix(0, nrow = n_sim, ncol = horizon + 1)
sim_sav[, 1] <- S0

# Тек портфельдің нақты сатып алу қабілеті индексі (100 тг -> 3 жылдан кейін)
sim_idx <- matrix(100, nrow = n_sim, ncol = horizon + 1)

# Корреляцияланған кездейсоқ шамаларды генерациялау (Холецкий жіктеуі)
L_chol <- chol(cov_mat)

for (t in 1:horizon) {
  z <- matrix(rnorm(n_sim * 2), ncol = 2) %*% L_chol
  r_inv <- mu_vec[1] + z[, 1]
  r_inf <- pmax(mu_vec[2] + z[, 2], 0)
  eps   <- rnorm(n_sim, mean = 0, sd = sigma_eps)
  
  g_real <- b[1] + b[2] * r_inv + b[3] * r_inf + b[4] * c_mean + b[5] * p_mean + eps
  sim_sav[, t + 1] <- sim_sav[, t] * (1 + g_real / 100)
  
  r_real_fisher <- ((1 + r_inv / 100) / (1 + r_inf / 100) - 1)
  sim_idx[, t + 1] <- sim_idx[, t] * (1 + r_real_fisher)
}

cat("\n=== МОНТЕ-КАРЛО СИМУЛЯЦИЯСЫНЫҢ НӘТИЖЕСІ (10 000 СЦЕНАРИЙ, 3 ЖЫЛ) ===\n")
cat(sprintf("Бастапқы нақты жинақ (2026-Q3): %.2f трлн тг\n", S0))
cat(sprintf("2029-Q3 болжамды нақты жинақ (Медиана): %.2f трлн тг\n", median(sim_sav[, horizon + 1])))
cat(sprintf("90%% сенімділік дәлізі (5%% - 95%%): %.2f – %.2f трлн тг\n",
            quantile(sim_sav[, horizon + 1], 0.05), quantile(sim_sav[, horizon + 1], 0.95)))
cat(sprintf("Тек инвест. портфельдің нақты құнсыздану ықтималдығы: %.1f%%\n",
            mean(sim_idx[, horizon + 1] < 100) * 100))

# Fan Chart (Желпуіш тәрізді болжам графигі) құру
mc_df <- data.frame(
  step = 0:horizon,
  q05  = apply(sim_sav, 2, quantile, probs = 0.05),
  q25  = apply(sim_sav, 2, quantile, probs = 0.25),
  q50  = apply(sim_sav, 2, median),
  q75  = apply(sim_sav, 2, quantile, probs = 0.75),
  q95  = apply(sim_sav, 2, quantile, probs = 0.95)
)

p5 <- ggplot(mc_df, aes(x = step)) +
  geom_ribbon(aes(ymin = q05, ymax = q95, fill = "90% сенімділік дәлізі (5%–95%)"), alpha = 0.25) +
  geom_ribbon(aes(ymin = q25, ymax = q75, fill = "50% ықтималдық дәлізі (25%–75%)"), alpha = 0.45) +
  geom_line(aes(y = q50, color = "Медианалық болжам (50%)"), linewidth = 1.2) +
  geom_hline(yintercept = S0, linetype = "dashed", color = "#C53030") +
  scale_fill_manual(values = c("90% сенімділік дәлізі (5%–95%)" = "#90CDF4",
                               "50% ықтималдық дәлізі (25%–75%)" = "#3182CE")) +
  scale_color_manual(values = c("Медианалық болжам (50%)" = "#1A365D")) +
  scale_x_continuous(breaks = seq(0, 12, by = 2),
                     labels = paste0("+", seq(0, 12, by = 2), " тоқсан")) +
  labs(title = "5-сурет. БЖЗҚ нақты жинақтарының 3 жылдық Монте-Карло болжамы (N = 10 000 симуляция)",
       subtitle = "2026 ж. III тоқсан бағасымен, трлн теңге (қызыл үзік сызық — ағымдағы деңгей: 26,87 трлн тг)",
       x = "Болжам көкжиегі", y = "Нақты зейнетақы жинақтары (трлн тг)",
       fill = NULL, color = NULL) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "top", plot.title = element_text(face = "bold"))

print(p5)
ggsave("R_fig5_monte_carlo.png", p5, width = 10, height = 5.5, dpi = 300)



# 2-МІНДЕТ: АСТАНА, АЛМАТЫ ЖӘНЕ АҚТӨБЕ ОБЛЫСЫ БОЙЫНША ИНФЛЯЦИЯНЫ САЛЫСТЫРУ
if (dir.exists("C:/Users/Zhani/Desktop")) setwd("C:/Users/Zhani/Desktop")

library(readxl)
library(dplyr)
library(tidyr)
library(ggplot2)

# 1. Өңірлік ТБИ файлын табу немесе таңдау ("Тұтыну бағасының индексі.xls")
reg_candidates <- c(
  "Тұтыну бағасының индексі.xls",
  "C:/Users/Zhani/Downloads/Тұтыну бағасының индексі.xls"
)
reg_path <- reg_candidates[file.exists(reg_candidates)][1]
if (is.na(reg_path)) {
  cat("\n>>> 'Тұтыну бағасының индексі.xls' файлын таңдаңыз <<<\n")
  reg_path <- file.choose()
}

df_reg <- read_excel(reg_path, sheet = 1, col_types = "text")

# Кезеңдер тұрған жолды табу (2016 ж. 1-ші тоқсандық ... 2026 ж. 3-ші тоқсандық)
hdr_row <- which(apply(df_reg, 1, function(r) any(grepl("2016 ж\\. 1-ші", r))))[1]
periods_raw <- as.character(df_reg[hdr_row, 2:ncol(df_reg)])
valid_cols  <- which(grepl("^(201[6-9]|202[0-6])", periods_raw))

periods_clean <- periods_raw[valid_cols]
year_vec      <- as.integer(sub("^(\\d{4}).*", "\\1", periods_clean))
quarter_vec   <- as.integer(sub(".*(\\d)-ші.*", "\\1", periods_clean))
period_label  <- paste0(year_vec, "-Q", quarter_vec)

# Өңір жолдарын іздеу (Астана, Алматы қаласы, Ақтөбе облысы)
reg_names <- trimws(as.character(df_reg[[1]]))
idx_astana <- which(grepl("Астана|Нұр-Сұлтан", reg_names, ignore.case = TRUE))[1]
idx_almaty <- which(grepl("^Алматы қ", reg_names, ignore.case = TRUE))[1]
idx_aktobe <- which(grepl("Ақтөбе", reg_names, ignore.case = TRUE))[1]

extract_region <- function(row_idx, label) {
  vals <- as.numeric(gsub(",", ".", as.character(df_reg[row_idx, valid_cols + 1])))
  data.frame(
    idx = seq_along(period_label),
    period = period_label,
    region = label,
    cpi_index = vals,
    inf_q_pct = vals - 100,
    stringsAsFactors = FALSE
  )
}

reg_long <- bind_rows(
  extract_region(idx_astana, "Астана қаласы"),
  extract_region(idx_almaty, "Алматы қаласы"),
  extract_region(idx_aktobe, "Ақтөбе облысы")
)

# Өңірлер бойынша жиынтық статистика (орташа, максимум, 2016-2026 жинақталған инфляция)
reg_summary <- reg_long %>%
  group_by(region) %>%
  summarise(
    Орташа_тоқсандық_инф_пайыз = round(mean(inf_q_pct, na.rm = TRUE), 2),
    Макс_тоқсандық_инф_пайыз   = round(max(inf_q_pct, na.rm = TRUE), 2),
    Жинақталған_инфляция_пайыз = round((prod(cpi_index / 100, na.rm = TRUE) - 1) * 100, 1),
    .groups = "drop"
  )

cat("\n=== 2-МІНДЕТ: ӨҢІРЛЕР БОЙЫНША ИНФЛЯЦИЯ САЛЫСТЫРУЫ (2016 Q1 – 2026 Q3) ===\n")
print(reg_summary)

# 6-сурет: 3 өңір бойынша тоқсандық инфляция динамикасы
tick_breaks <- seq(1, length(period_label), by = 4)
tick_labels <- period_label[tick_breaks]

p6 <- ggplot(reg_long, aes(x = idx, y = inf_q_pct, color = region)) +
  geom_line(linewidth = 0.95) +
  geom_point(size = 1.6) +
  scale_color_manual(values = c(
    "Астана қаласы" = "#1B365D",
    "Алматы қаласы" = "#C53030",
    "Ақтөбе облысы" = "#2F855A"
  )) +
  scale_x_continuous(breaks = tick_breaks, labels = tick_labels) +
  labs(
    title = "6-сурет. Астана, Алматы және Ақтөбе облысы бойынша тоқсандық инфляция (2016–2026 жж.)",
    x = "Есепті тоқсан", y = "Тоқсандық инфляция (%)", color = "Өңір:"
  ) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "top", axis.text.x = element_text(angle = 45, hjust = 1),
        plot.title = element_text(face = "bold"))

print(p6)
ggsave("R_fig6_regional_cpi.png", p6, width = 11, height = 5.2, dpi = 300)

# 3-МІНДЕТ: НАҚТЫ ЖӘНЕ ЖИНАҚТАЛҒАН ТАБЫСТЫЛЫҚТЫ (CUMULATIVE RETURN) ЕСЕПТЕУ
# Егер жадта df_q болмаса, алдыңғы кодтағы df_q кестесін пайдаланады
cum_df <- df_q %>%
  filter(!is.na(inv_return_q_pct)) %>%
  mutate(
    idx_c = row_number(),
    cum_nom_return_pct  = (cumprod(1 + inv_return_q_pct / 100) - 1) * 100,
    cum_inflation_pct   = (cumprod(1 + inflation_q_pct / 100) - 1) * 100,
    cum_real_return_pct = (cumprod(1 + real_return_q_pct / 100) - 1) * 100
  )

cat("\n=== 3-МІНДЕТ: 2016 Q2 – 2026 Q3 ЖИНАҚТАЛҒАН ТАБЫСТЫЛЫҚ ҚОРЫТЫНДЫСЫ ===\n")
cat(sprintf("Жинақталған номиналды инвест. табыстылық: %.2f%%\n", tail(cum_df$cum_nom_return_pct, 1)))
cat(sprintf("Жинақталған инфляция (ТБИ өсімі):         %.2f%%\n", tail(cum_df$cum_inflation_pct, 1)))
cat(sprintf("Жинақталған НАҚТЫ табыстылық:            %.2f%%\n", tail(cum_df$cum_real_return_pct, 1)))

# 7-сурет: Жинақталған номиналды табыстылық vs Инфляция vs Нақты табыстылық
cum_long <- cum_df %>%
  select(idx_c, period, cum_nom_return_pct, cum_inflation_pct, cum_real_return_pct) %>%
  pivot_longer(cols = starts_with("cum_"), names_to = "metric", values_to = "val") %>%
  mutate(metric = recode(metric,
                         "cum_nom_return_pct"  = "Жинақталған номиналды табыстылық (%)",
                         "cum_inflation_pct"   = "Жинақталған инфляция (%)",
                         "cum_real_return_pct" = "Жинақталған нақты табыстылық (%)"
  ))

c_breaks <- seq(1, nrow(cum_df), by = 4)
c_labels <- cum_df$period[c_breaks]

p7 <- ggplot(cum_long, aes(x = idx_c, y = val, color = metric)) +
  geom_line(linewidth = 1.15) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "black", linewidth = 0.5) +
  scale_color_manual(values = c(
    "Жинақталған номиналды табыстылық (%)" = "#1B365D",
    "Жинақталған инфляция (%)"             = "#C53030",
    "Жинақталған нақты табыстылық (%)"     = "#2F855A"
  )) +
  scale_x_continuous(breaks = c_breaks, labels = c_labels) +
  labs(
    title = "7-сурет. БЖЗҚ жинақталған номиналды және нақты табыстылығы (2016 Q2 – 2026 Q3)",
    x = "Есепті тоқсан", y = "Жинақталған өсім (%)", color = NULL
  ) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "top", axis.text.x = element_text(angle = 45, hjust = 1),
        plot.title = element_text(face = "bold"))

print(p7)
ggsave("R_fig7_cumulative_return.png", p7, width = 11, height = 5.2, dpi = 300)
