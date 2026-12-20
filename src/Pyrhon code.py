import io
import os
import re
import numpy as np
import pandas as pd
import statsmodels.api as sm
import statsmodels.formula.api as smf
import statsmodels.graphics.gofplots as gofplots
from statsmodels.graphics.tsaplots import plot_acf
from statsmodels.tsa.stattools import adfuller
from statsmodels.stats.outliers_influence import variance_inflation_factor
from statsmodels.stats.anova import anova_lm
import matplotlib.pyplot as plt
import seaborn as sns

plt.rcParams["font.sans-serif"] = "DejaVu Sans"
plt.rcParams["axes.unicode_minus"] = False
sns.set_style("whitegrid")

# ==============================================================================
# 0. ФАЙЛ ЖОЛДАРЫН АВТОМАТТЫ ТАБУ (.xlsx немесе .xls)
# ==============================================================================
BASE_DIR = r"C:\Users\Zhani\Desktop\actuarial mathematics"

def find_excel(base_name):
    for ext in [".xlsx", ".xls"]:
        full_path = os.path.join(base_DIR, base_name + ext)
        if os.path.exists(full_path):
            return full_path
    return None

# Өзіміздің базалық папка (кіші әріппен де қате бермес үшін)
base_DIR = BASE_DIR

file_regions = find_excel("Тұтыну бағасының индексі")
file_goods = find_excel("Тұтыну бағасының индексі Тұтыну тауарлар мен қызметтер")
enpf_path = find_excel("2016-2026 қор көрсеткіші")

print("Табылған файлдар:")
print("  file_regions:", file_regions)
print("  file_goods:  ", file_goods)
print("  enpf_path:   ", enpf_path)

# ==============================================================================
# 1. ТБИ ЖӘНЕ БЖЗҚ ДЕРЕКТЕРІН ТЕКСЕРУ (файлдар бар болса)
# ==============================================================================
if file_regions and file_goods:
    df_reg = pd.read_excel(file_regions, sheet_name="Лист1")
    df_gds = pd.read_excel(file_goods, sheet_name="Лист1")
    print("\nФайл 1 метадеректері:", df_reg.iloc[4, 0], "|", df_reg.iloc[7, 0])
    print("Файл 2 метадеректері:", df_gds.iloc[4, 0], "|", df_gds.iloc[7, 0])

    cpi_from_reg = df_reg.iloc[10, 1:].values
    cpi_from_gds = df_gds.iloc[11, 1:].values
    print("Екі файлдағы ҚР бойынша мәндер 100% бірдей ме?:", np.array_equal(cpi_from_reg, cpi_from_gds))

# ==============================================================================
# 2. БІРІКТІРІЛГЕН БЖЗҚ + ТБИ ТОҚСАНДЫҚ ДЕРЕКТЕРІ (2016 Q1 – 2026 Q3, 43 тоқсан)
# ==============================================================================
raw_csv = """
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
"""

df_q = pd.read_csv(io.StringIO(raw_csv.strip()))
df_q["period"] = df_q["year"].astype(str) + "-Q" + df_q["quarter"].astype(str)
df_q["inflation_q_pct"] = df_q["cpi_index"] - 100.0
df_q["inv_return_q_pct"] = (df_q["net_inv_q"] / df_q["savings_end"].shift(1)) * 100
df_q["real_return_q_pct"] = ((1 + df_q["inv_return_q_pct"] / 100) / (1 + df_q["inflation_q_pct"] / 100) - 1) * 100
df_q["savings_growth_pct"] = df_q["savings_end"].pct_change() * 100
df_q["real_savings_growth_pct"] = ((1 + df_q["savings_growth_pct"] / 100) / (1 + df_q["inflation_q_pct"] / 100) - 1) * 100
df_q["contrib_ratio_pct"] = (df_q["contrib_opv_q"] / df_q["savings_end"].shift(1)) * 100
df_q["payout_ratio_pct"] = (df_q["payouts_q"] / df_q["savings_end"].shift(1)) * 100

mod_df = df_q.dropna().reset_index(drop=True)
df_q.to_excel(os.path.join(BASE_DIR, "ENPF_CPI_Quarterly_2016_2026.xlsx"), index=False)

# ==============================================================================
# 3. ADF, OLS (HAC), VIF ЖӘНЕ B-SPLINE + ANOVA
# ==============================================================================
print("\n=== ADF СТАЦИОНАРЛЫҚ ТЕСТІ ===")
for col in ["savings_end", "inv_return_q_pct", "inflation_q_pct", "real_return_q_pct", "payout_ratio_pct"]:
    adf_stat, p_val, *_ = adfuller(df_q[col].dropna(), autolag="AIC")
    print(f"ADF {col:20s}: stat={adf_stat:7.3f}, p-value={p_val:.4f}")

X = sm.add_constant(mod_df[["inv_return_q_pct", "inflation_q_pct", "contrib_ratio_pct", "payout_ratio_pct"]])
model_nom = sm.OLS(mod_df["savings_growth_pct"], X).fit(cov_type="HAC", cov_kwds={"maxlags": 2})
model_real = sm.OLS(mod_df["real_savings_growth_pct"], X).fit(cov_type="HAC", cov_kwds={"maxlags": 2})

print("\n--- 1-МОДЕЛЬ: Номиналды өсім (%) [HAC SE] ---")
print(model_nom.summary().tables[1])
print(f"R2 = {model_nom.rsquared:.4f} | Adj R2 = {model_nom.rsquared_adj:.4f} | AIC = {model_nom.aic:.2f}")

print("\n--- 2-МОДЕЛЬ: Нақты өсім (%) [HAC SE] ---")
print(model_real.summary().tables[1])
print(f"R2 = {model_real.rsquared:.4f} | Adj R2 = {model_real.rsquared_adj:.4f} | AIC = {model_real.aic:.2f}")

vif = pd.DataFrame({
    "Айнымалы": X.columns[1:],
    "VIF": [variance_inflation_factor(X.values, i) for i in range(1, X.shape[1])]
})
print("\n--- VIF ДИАГНОСТИКАСЫ ---")
print(vif.to_string(index=False))

model_lin = smf.ols("real_savings_growth_pct ~ inv_return_q_pct + inflation_q_pct + contrib_ratio_pct + payout_ratio_pct", data=mod_df).fit()
model_spline = smf.ols("real_savings_growth_pct ~ inv_return_q_pct + bs(inflation_q_pct, df=4) + contrib_ratio_pct + bs(payout_ratio_pct, df=4)", data=mod_df).fit()

print("\n=== ANOVA САЛЫСТЫРУЫ (Сызықтық OLS vs B-Spline) ===")
print(anova_lm(model_lin, model_spline))
print(f"AIC салыстыруы -> Сызықтық: {model_lin.aic:.2f} | Сплайн: {model_spline.aic:.2f}")

# ==============================================================================
# 4. ЖИНАҚТАЛҒАН ТАБЫСТЫЛЫҚ (CUMULATIVE RETURN, 2016 Q2 – 2026 Q3)
# ==============================================================================
mod_df["cum_nom_return_pct"] = ((1 + mod_df["inv_return_q_pct"] / 100).cumprod() - 1) * 100
mod_df["cum_inflation_pct"] = ((1 + mod_df["inflation_q_pct"] / 100).cumprod() - 1) * 100
mod_df["cum_real_return_pct"] = ((1 + mod_df["real_return_q_pct"] / 100).cumprod() - 1) * 100

print("\n=== ЖИНАҚТАЛҒАН ТАБЫСТЫЛЫҚ ҚОРЫТЫНДЫСЫ ===")
print(f"Жинақталған номиналды инвест. табыстылық: {mod_df['cum_nom_return_pct'].iloc[-1]:.2f}%")
print(f"Жинақталған инфляция (ТБИ өсімі):         {mod_df['cum_inflation_pct'].iloc[-1]:.2f}%")
print(f"Жинақталған НАҚТЫ табыстылық:            {mod_df['cum_real_return_pct'].iloc[-1]:.2f}%")

# ==============================================================================
# 5. МОНТЕ-КАРЛО СТОХАСТИКАЛЫҚ СИМУЛЯЦИЯСЫ (10 000 СЦЕНАРИЙ, 3 ЖЫЛ)
# ==============================================================================
np.random.seed(42)
n_sim, horizon = 10000, 12

mu_vec = mod_df[["inv_return_q_pct", "inflation_q_pct"]].mean().values
cov_mat = mod_df[["inv_return_q_pct", "inflation_q_pct"]].cov().values

recent_df = mod_df[mod_df["year"] >= 2023]
c_mean = recent_df["contrib_ratio_pct"].mean()
p_mean = recent_df["payout_ratio_pct"].mean()

b = model_lin.params.values
sigma_eps = np.sqrt(model_lin.mse_resid)

S0 = df_q["savings_end"].iloc[-1] / 1e9  # 26.87 трлн тг
sim_sav = np.zeros((n_sim, horizon + 1))
sim_sav[:, 0] = S0
sim_idx = np.full((n_sim, horizon + 1), 100.0)

for t in range(1, horizon + 1):
    shocks = np.random.multivariate_normal(mu_vec, cov_mat, size=n_sim)
    r_inv = shocks[:, 0]
    r_inf = np.maximum(shocks[:, 1], 0.0)
    eps = np.random.normal(0, sigma_eps, size=n_sim)

    g_real = b[0] + b[1] * r_inv + b[2] * r_inf + b[3] * c_mean + b[4] * p_mean + eps
    sim_sav[:, t] = sim_sav[:, t - 1] * (1 + g_real / 100.0)
    sim_idx[:, t] = sim_idx[:, t - 1] * ((1 + r_inv / 100.0) / (1 + r_inf / 100.0))

print("\n=== МОНТЕ-КАРЛО СИМУЛЯЦИЯСЫНЫҢ НӘТИЖЕСІ (10 000 СЦЕНАРИЙ, 3 ЖЫЛ) ===")
print(f"Бастапқы нақты жинақ (2026-Q3): {S0:.2f} трлн тг")
print(f"2029-Q3 болжамды нақты жинақ (Медиана): {np.median(sim_sav[:, -1]):.2f} трлн тг")
print(f"90% сенімділік дәлізі (5% - 95%): {np.percentile(sim_sav[:, -1], 5):.2f} – {np.percentile(sim_sav[:, -1], 95):.2f} трлн тг")
print(f"Тек инвест. портфельдің нақты құнсыздану ықтималдығы: {(sim_idx[:, -1] < 100).mean() * 100:.1f}%")

# ==============================================================================
# 6. ВИЗУАЛИЗАЦИЯЛАРДЫ САҚТАУ (300 DPI)
# ==============================================================================
# 1-сурет
fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(12, 8), sharex=True)
ax1.plot(df_q["period"], df_q["inv_return_q_pct"], marker="o", markersize=4, color="#1B365D", linewidth=2, label="Номиналды инвест. табыстылық (%)")
ax1.plot(df_q["period"], df_q["inflation_q_pct"], marker="s", markersize=4, color="#C53030", linewidth=2, linestyle="--", label="Тоқсандық инфляция (%)")
ax1.axhline(0, color="black", linewidth=0.8)
ax1.set_title("1-сурет. БЖЗҚ номиналды инвестициялық табыстылығы мен инфляция динамикасы (2016–2026 жж.)", fontsize=12, fontweight="bold")
ax1.set_ylabel("Пайыз (%)")
ax1.legend(loc="upper left")

colors = ["#2F855A" if val >= 0 else "#C53030" for val in df_q["real_return_q_pct"].fillna(0)]
ax2.bar(df_q["period"], df_q["real_return_q_pct"], color=colors, alpha=0.85)
ax2.axhline(0, color="black", linewidth=1)
ax2.set_title("БЖЗҚ портфелінің нақты (инфляциядан тазартылған) тоқсандық табыстылығы (%)", fontsize=11, fontweight="bold")
ax2.set_ylabel("Нақты табыстылық (%)")
ax2.set_xlabel("Есепті тоқсан")
ticks = df_q["period"][::4]
ax2.set_xticks(ticks)
ax2.set_xticklabels(ticks, rotation=45)
plt.tight_layout()
plt.savefig("py_fig1_time_series_dynamics.png", dpi=300)
plt.close()

# 2-сурет
fig, axes = plt.subplots(1, 3, figsize=(15, 4.8))
for ax, (col, xlabel, col_hex) in zip(axes, [
    ("inv_return_q_pct", "Инвестициялық табыстылық (%)", "#1B365D"),
    ("inflation_q_pct", "Тоқсандық инфляция (%)", "#C53030"),
    ("payout_ratio_pct", "Зейнетақы төлемдері үлесі (%)", "#D69E2E")
]):
    sns.regplot(data=mod_df, x=col, y="real_savings_growth_pct", ax=ax,
                scatter_kws={"color": col_hex, "alpha": 0.7, "s": 45},
                line_kws={"color": "#1A202C", "linewidth": 2})
    ax.set_xlabel(xlabel, fontsize=10, fontweight="bold")
    ax.set_ylabel("Жинақтардың нақты өсімі (%)" if ax == axes[0] else "")
fig.suptitle("2-сурет. Негізгі факторлардың зейнетақы жинақтарының нақты өсіміне әсері (N=42)", fontsize=12, fontweight="bold", y=1.02)
plt.tight_layout()
plt.savefig("py_fig2_scatter_relationships.png", dpi=300, bbox_inches="tight")
plt.close()

# 3-сурет
residuals, fitted = model_lin.resid, model_lin.fittedvalues
fig, axes = plt.subplots(1, 3, figsize=(15, 4.5))
axes[0].scatter(fitted, residuals, color="#2C5282", alpha=0.75)
axes[0].axhline(0, color="#C53030", linestyle="--", linewidth=1.2)
axes[0].set_title("Residuals vs Fitted")
gofplots.qqplot(residuals, line="s", ax=axes[1], markerfacecolor="#2C5282", markeredgecolor="#2C5282", alpha=0.75)
axes[1].set_title("Normal Q-Q Plot")
plot_acf(residuals, lags=12, ax=axes[2], color="#2C5282", vlines_kwargs={"colors": "#2C5282"})
axes[2].set_title("Қалдықтардың автокорреляциясы (ACF)")
fig.suptitle("3-сурет. Базалық сызықтық OLS моделінің қалдықтар диагностикасы", fontsize=12, fontweight="bold", y=1.02)
plt.tight_layout()
plt.savefig("py_fig3_ols_diagnostics.png", dpi=300, bbox_inches="tight")
plt.close()

# 4-сурет
inf_grid = np.linspace(mod_df["inflation_q_pct"].min(), mod_df["inflation_q_pct"].max(), 100)
pred_df = pd.DataFrame({
    "inv_return_q_pct": mod_df["inv_return_q_pct"].mean(),
    "inflation_q_pct": inf_grid,
    "contrib_ratio_pct": mod_df["contrib_ratio_pct"].mean(),
    "payout_ratio_pct": mod_df["payout_ratio_pct"].mean()
})
pred_sp = model_spline.get_prediction(pred_df).summary_frame(alpha=0.05)
pred_ln = model_lin.predict(pred_df)

plt.figure(figsize=(9.5, 5.2))
plt.scatter(mod_df["inflation_q_pct"], mod_df["real_savings_growth_pct"], color="#2C5282", alpha=0.65, label="Нақты тоқсандық мәндер")
plt.plot(inf_grid, pred_sp["mean"], color="#C53030", linewidth=2.5, label="Кубтық B-Spline (df=4)")
plt.fill_between(inf_grid, pred_sp["mean_ci_lower"], pred_sp["mean_ci_upper"], color="#C53030", alpha=0.15, label="95% сенім аралығы")
plt.plot(inf_grid, pred_ln, color="#1A202C", linestyle="--", linewidth=1.8, label="Сызықтық OLS")
plt.title("4-сурет. Инфляцияның зейнетақы жинақтарының нақты өсіміне әсері: B-Spline vs OLS", fontweight="bold")
plt.xlabel("Тоқсандық инфляция (%)")
plt.ylabel("Жинақтардың нақты өсім қарқыны (%)")
plt.legend()
plt.tight_layout()
plt.savefig("py_fig4_spline_vs_linear.png", dpi=300)
plt.close()

# 5-сурет
steps = np.arange(horizon + 1)
q05, q25, q50, q75, q95 = np.percentile(sim_sav, [5, 25, 50, 75, 95], axis=0)

plt.figure(figsize=(10, 5.5))
plt.fill_between(steps, q05, q95, color="#90CDF4", alpha=0.35, label="90% сенімділік дәлізі (5%–95%)")
plt.fill_between(steps, q25, q75, color="#3182CE", alpha=0.45, label="50% ықтималдық дәлізі (25%–75%)")
plt.plot(steps, q50, color="#1A365D", linewidth=2.5, label="Медианалық болжам (50%)")
plt.axhline(S0, color="#C53030", linestyle="--", linewidth=1.5, label=f"Ағымдағы деңгей ({S0:.2f} трлн тг)")
plt.xticks(np.arange(0, 13, 2), [f"+{i} тоқсан" for i in range(0, 13, 2)])
plt.title("5-сурет. БЖЗҚ нақты жинақтарының 3 жылдық Монте-Карло болжамы (N = 10 000 симуляция)", fontweight="bold")
plt.xlabel("Болжам көкжиегі")
plt.ylabel("Нақты зейнетақы жинақтары (трлн тг)")
plt.legend(loc="upper left")
plt.tight_layout()
plt.savefig("py_fig5_monte_carlo.png", dpi=300)
plt.close()

# 6-сурет: Өңірлік инфляция салыстыруы
if file_regions:
    df_reg = pd.read_excel(file_regions, sheet_name="Лист1")
    periods_all = df_reg.iloc[9, 1:].astype(str).values
    mask_16_26 = [bool(re.match(r"^(201[6-9]|202[0-6])", p)) for p in periods_all]
    p_clean = [f"{p[:4]}-Q{re.search(r'(\d)-ші', p).group(1)}" for p in periods_all[mask_16_26]]

    regions_map = {"Астана қаласы": "#1B365D", "Алматы қаласы": "#C53030", "Ақтөбе облысы": "#2F855A"}
    plt.figure(figsize=(11, 5.2))
    print("\n=== ӨҢІРЛЕР БОЙЫНША ИНФЛЯЦИЯ САЛЫСТЫРУЫ (2016 Q1 – 2026 Q3) ===")
    for r_name, r_col in regions_map.items():
        row_match = df_reg[df_reg.iloc[:, 0].astype(str).str.strip().str.contains(r_name.split()[0], case=False, na=False)]
        if not row_match.empty:
            cpi_vals = row_match.iloc[0, 1:].values[mask_16_26]
            cpi_vals = pd.Series(cpi_vals).astype(str).str.replace(",", ".").astype(float).values
            inf_vals = cpi_vals - 100.0
            cum_inf_reg = (np.prod(cpi_vals / 100.0) - 1) * 100
            print(f"{r_name:16s} -> Орташа: {inf_vals.mean():.2f}% | Макс: {inf_vals.max():.2f}% | Жинақталған: {cum_inf_reg:.1f}%")
            plt.plot(p_clean, inf_vals, marker="o", markersize=4, linewidth=2, color=r_col, label=r_name)

    plt.xticks(p_clean[::4], rotation=45)
    plt.title("6-сурет. Астана, Алматы және Ақтөбе облысы бойынша тоқсандық инфляция (2016–2026 жж.)", fontweight="bold")
    plt.xlabel("Есепті тоқсан")
    plt.ylabel("Тоқсандық инфляция (%)")
    plt.legend()
    plt.tight_layout()
    plt.savefig("py_fig6_regional_cpi.png", dpi=300)
    plt.close()

# 7-сурет
plt.figure(figsize=(11, 5.2))
plt.plot(mod_df["period"], mod_df["cum_nom_return_pct"], color="#1B365D", linewidth=2.3, label="Жинақталған номиналды табыстылық (%)")
plt.plot(mod_df["period"], mod_df["cum_inflation_pct"], color="#C53030", linewidth=2.3, label="Жинақталған инфляция (%)")
plt.plot(mod_df["period"], mod_df["cum_real_return_pct"], color="#2F855A", linewidth=2.3, label="Жинақталған нақты табыстылық (%)")
plt.axhline(0, color="black", linestyle="--", linewidth=0.8)
plt.xticks(mod_df["period"][::4], rotation=45)
plt.title("7-сурет. БЖЗҚ жинақталған номиналды және нақты табыстылығы (2016 Q2 – 2026 Q3)", fontweight="bold")
plt.xlabel("Есепті тоқсан")
plt.ylabel("Жинақталған өсім (%)")
plt.legend(loc="upper left")
plt.tight_layout()
plt.savefig("py_fig7_cumulative_return.png", dpi=300)
plt.close()

print("\nБарлық модельдер есептелді және графиктер (py_fig1 – py_fig7) сәтті сақталды!")
