# Real Value & Inflation Erosion Analysis of Kazakhstan's Pension Fund (ENPF, 2016–2026)

[![Python 3.10+](https://img.shields.io/badge/Python-3.10%2B-blue.svg)](https://www.python.org/)
[![R 4.x](https://img.shields.io/badge/R-4.x-276DC3.svg)](https://www.r-project.org/)
[![Econometrics](https://img.shields.io/badge/Methods-OLS--HAC%20%7C%20B--Spline%20%7C%20Monte%20Carlo-2e7d32.svg)](#methodology)

An empirical econometric and stochastic modeling study evaluating how inflation, investment returns, mandatory pension contributions, and early withdrawals affected the **real purchasing power** of Kazakhstan's Unified Accumulative Pension Fund (**ENPF**) from **2016 Q1 to 2026 Q3** ($N = 43$ quarters).

---

## Executive Summary & Key Findings

1. **The Nominal vs. Real Return Illusion (+156.30% vs. +2.09%):**
   - Over 10.5 years (42 full investment quarters from 2016 Q2 to 2026 Q3), ENPF's compounded nominal investment return reached **+156.30%**.
   - However, cumulative Consumer Price Index (CPI) inflation over the exact same period reached **+151.06%**.
   - Using the exact Fisher equation, cumulative **real (inflation-adjusted) investment return was only +2.09%** (~0.20% annualized). Total fund expansion from **6.06T KZT** to **26.87T KZT** (4.43x) was therefore driven primarily by mandatory contributor inflows rather than real portfolio compounding.

2. **Regional Inflation Divergence:**
   - Cumulative CPI inflation varied substantially across major regions between 2016 Q1 and 2026 Q3: **184.1%** in Astana (mean 2.47%/qtr), **162.0%** in Almaty (mean 2.27%/qtr), and **157.0%** in Aktobe Region (mean 2.23%/qtr), imposing steeper real purchasing-power erosion on contributors in major metropolitan centers.

3. **Multifactor Econometric Decomposition ($R^2 = 0.9890$):**
   - Multifactor OLS regression with **Newey–West HAC** standard errors (`maxlags = 2`) explains **98.90%** of quarterly real savings growth variance ($R^2 = 0.9890$, $\text{Adj. } R^2 = 0.9878$, $\text{VIF} < 1.65$):
     - **Nominal Investment Return (`inv_return_q_pct`):** $\hat{\beta}_1 = +0.9863$ ($p < 0.001$)
     - **Quarterly CPI Inflation (`inflation_q_pct`):** $\hat{\beta}_2 = -0.9219$ ($p < 0.001$) — acting as an almost 1-for-1 real erosion tax on accumulated assets
     - **Mandatory Contribution Ratio (`contrib_ratio_pct`):** $\hat{\beta}_3 = +0.9835$ ($p < 0.001$)
     - **Pension Payout Ratio (`payout_ratio_pct`):** $\hat{\beta}_4 = -0.8576$ ($p < 0.001$), capturing the 2021–2022 lump-sum early withdrawal shock

4. **Linearity Validation (Cubic B-Spline vs. OLS):**
   - Testing for threshold/non-linear inflation effects using a **Cubic B-Spline ($df = 4$)** yields no statistically significant improvement over standard linear OLS (nested ANOVA $F = 1.123, p = 0.3723$; AIC worsens from `22.53` to `26.27`), supporting parsimonious linear specification.

5. **3-Year Stochastic Forecast (10,000 Cholesky Monte Carlo Scenarios):**
   - Projecting 12 quarters ahead to **2029 Q3** from a starting base of **26.87T KZT** (in constant 2026 Q3 prices), median real ENPF assets reach **32.58T KZT** (90% CI: **28.64T – 37.14T KZT**).
   - However, excluding new contributions, the **standalone investment portfolio faces a 47.0% probability of losing real purchasing power** over the 3-year horizon.

---

## Visual Results

### 1. Quarterly Nominal Return, CPI Inflation & Fisher Real Return
![Quarterly Nominal vs Real Returns](figures/01_nominal_vs_real_returns.png)

### 2. Cumulative Compounded Purchasing Power (2016 Q1 = 100)
![Cumulative Compounded Returns](figures/02_cumulative_returns.png)

### 3. Linearity Validation: Cubic B-Spline ($df=4$) vs. Linear OLS
![Cubic B-Spline vs OLS](figures/03_bspline_vs_ols.png)

### 4. 3-Year Monte Carlo Stochastic Forecast (10,000 Scenarios)

![Monte Carlo Fan Chart](figures/04_monte_carlo_fan_chart.png)

<details>
<summary><b>Additional R Visualizations (R_fig1 – R_fig7, original Kazakh labels)</b></summary>

![Time Series Dynamics](figures/R_fig1_time_series_dynamics.png)
![Scatter Relationships](figures/R_fig2_scatter_relationships.png)
![OLS Diagnostics](figures/R_fig3_ols_diagnostics.png)
![Spline vs Linear](figures/R_fig4_spline_vs_linear.png)
![Monte Carlo Simulation](figures/R_fig5_monte_carlo.png)
![Regional CPI](figures/R_fig6_regional_cpi.png)
![Cumulative Return](figures/R_fig7_cumulative_return.png)

</details>

---

## Data Sources & ETL Pipeline

- **Data Sources:**
  - **ENPF (`enpf.kz`):** 129 monthly statistical bulletins covering February 1, 2016 through October 1, 2026.
  - **Bureau of National Statistics (`stat.gov.kz`):** Quarterly Consumer Price Index (CPI) series for Kazakhstan, Astana, Almaty, and Aktobe Region.
- **ETL Transformations:**
  1. **Calendar Alignment:** Shifted 1st-of-the-month reporting dates back by one calendar month (`01.02.2016` $\rightarrow$ `2016-01`) to match true economic activity periods.
  2. **YTD De-cumulation:** Converted cumulative Year-To-Date (YTD) flows (contributions, payouts, net investment income) into discrete monthly flows ($X_m = X_m^{\text{YTD}} - X_{m-1}^{\text{YTD}}$ for $m \ge 2$).
  3. **Structural Homogeneity:** Isolated individual contributor accounts (Table 1 of ENPF reports) from employer mandatory pension contributions (OPVR, introduced in January 2024) to avoid artificial structural breaks.
  4. **Quarterly Aggregation:** Summed monthly flows across each calendar quarter while taking end-of-quarter stock balances (`Mar`, `Jun`, `Sep`, `Dec`).

---

## Repository Structure

```text
enpf-pension-real-return-analysis/
├── README.md                          # Project overview, methodology & empirical results
├── requirements.txt                   # Python dependencies
├── data/
│   └── ENPF_quarterly_2016_2026.csv   # Cleaned 43-quarter dataset (2016 Q1 – 2026 Q3)
├── src/
│   ├── python_code.py                 # Full Python pipeline (ADF, VIF, OLS-HAC, B-Spline, Monte Carlo, plots)
│   └── r_code.R                       # Equivalent R script (sandwich, lmtest, splines, car, tseries)
└── figures/                           # High-resolution (300 DPI) output charts
    ├── 01_nominal_vs_real_returns.png
    ├── 02_cumulative_returns.png
    ├── 03_bspline_vs_ols.png
    ├── 04_monte_carlo_fan_chart.png
    ├── R_fig1_time_series_dynamics.png
    ├── R_fig2_scatter_relationships.png
    ├── R_fig3_ols_diagnostics.png
    ├── R_fig4_spline_vs_linear.png
    ├── R_fig5_monte_carlo.png
    ├── R_fig6_regional_cpi.png
    └── R_fig7_cumulative_return.png
```

---

## Quickstart & Reproducibility

### Python
```bash
pip install -r requirements.txt
python "src/python_code.py"
```

### R
```r
install.packages(c("dplyr", "ggplot2", "splines", "sandwich", "lmtest", "car", "tseries"))
source("src/r_code.R")
```

---

## Author & Team Attribution

Developed as a 4-member quantitative research project in **Applied Statistics & Actuarial Mathematics** at L.N. Gumilyov Eurasian National University (ENU), Astana, Kazakhstan:
- **Zhanibek Askhanbay** — Econometric modeling, Monte Carlo stochastic simulation, R/Python implementation, and synthesis.
- **Project Team (4 members)** — Data engineering & ETL pipeline, regional CPI comparison, linear & B-spline specification, and stochastic forecasting.
