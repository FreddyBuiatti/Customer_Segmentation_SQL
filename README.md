# Customer Segmentation: Who Responds to Campaigns?

Which customers are most likely to respond to the next campaign — and how should a limited budget be targeted?

**Author:** Frederico Bonatti Buiatti e Espindola (Freddy Buiatti) — Junior Data Analyst, Olimpo Tech
**Skills shown:** SQL (CTEs, `CASE` bands, ranking), Python (pandas, matplotlib), customer segmentation, data cleaning

## Business question

A company has 2,240 customers and a limited campaign budget. Which customers are most likely to respond to the next campaign — and how should the audience be segmented so the budget goes to the people most likely to buy?

## Dataset

- **Source:** Kaggle, [Customer Personality Analysis](https://www.kaggle.com/datasets/imakash3011/customer-personality-analysis) (Dr. Omar Romero-Hernandez), file `marketing_campaign.csv` — included here in `data/`. Downloaded via the Hugging Face mirror [`MLLab-TS/customer_personality_analysis`](https://huggingface.co/datasets/MLLab-TS/customer_personality_analysis) (same file, verified: 2,240 rows, 29 columns, 334 responders).
- **Size:** 2,240 customers, 29 columns. Enrolment (`Dt_Customer`) 2012-07-30 to 2014-06-29; data current 2014-07-01.
- **Target:** `Response` — 1 if the customer responded to the last campaign. Base rate: 334 / 2,240 = **14.9%**.
- **Quality (verified):** 0 duplicated IDs; `Income` missing for 24 customers (1.1%); 3 customers born in 1893/1899/1900 (age 114+ — implausible, `Age` set to missing for `Year_Birth < 1940`); `Marital_Status` has 7 junk values (`Alone` ×3, `Absurd` ×2, `YOLO` ×2) — flagged, not silently recoded.

## Methods

1. **Cleaning:** tab-separated file (`sep='\t'`); derived `Total_Spent` (sum of six product-spend columns), `Prior_Accepted` (campaigns 1–5 accepted), `Age = 2014 - Year_Birth`, `Recency_Band` (0–14 / 15–30 / 31–60 / 61–90 / 91+ days), `Main_Channel` (channel with the most purchases).
2. **SQL:** 6 business questions in `sql/segmentation.sql`, tested with DuckDB against the CSV (same definitions as the notebook).
3. **Notebook:** `notebooks/segmentation.ipynb` — executed without errors, with two charts.

## Key findings (all computed from the 2,240 rows)

1. **Base rate: 14.9%.** 334 responders out of 2,240 customers. Mean total spend $605.80 per customer ($1,356,988 total); mean recency 49.1 days.
2. **Prior campaign acceptance is the strongest signal.** Customers who accepted ≥ 1 earlier campaign respond at **40.6%**, vs **8.2%** for those who accepted none — a 5× gap. It is monotonic: 1 prior acceptance → 31.1%, 2 → 50.6%, 3 → 79.5%, 4 → 90.9%. Only 463 customers (20.7%) accepted any earlier campaign, but they hold 188 of the 334 responders (56.3%).
3. **Recency matters, but less.** Response falls steadily with days since last purchase: **29.9%** (0–14 days), 18.2% (15–30), 13.6% (31–60), 9.2% (61–90), **5.6%** (91+ days).
4. **Responders spend more and earn more.** Mean total spend **$987** vs $539 for non-responders (medians $1,058 vs $314 — not a few big spenders); mean income **$60,210** vs $50,839 (medians $64,090 vs $50,150).
5. **Channel mix:** by main purchase channel, Catalogue **34.3%** (n=137, mean spend $1,344), Web **24.9%** (n=337, $672), Store **11.5%** (n=1,766, $536). The catalogue group is small and channel is probably a proxy for the same high-spend prior-acceptors — it refines the shortlist, it does not replace the Q2/Q3 rule.
6. **The targeting rule works.** `Prior_Accepted >= 1 AND Recency <= 60 days` picks **290 customers (12.9% of the base)** with a **49.0%** response rate — 3.3× the base rate — capturing **142 of the 334 responders (42.5%)** at a mean spend of **$1,065** vs $606 overall.

The two-way split underneath the rule:

|  | Recency ≤ 60 days | Recency > 60 days |
|---|---|---|
| Accepted ≥ 1 earlier campaign | **49.0%** (n=290) | 26.6% (n=173) |
| Accepted no earlier campaign | 11.0% (n=1,088) | 3.8% (n=689) |

Prior acceptance matters more than recency: even stale prior-acceptors (26.6%) beat fresh never-acceptors (11.0%).

## Business recommendations

- **Contact the 290-customer shortlist first** (prior acceptance + bought in the last 60 days, ranked by spend) — expect ~49% response, ~142 responses from 290 contacts instead of ~43 from a random 290.
- **Do not spend the budget on the 689 never-acceptors who last bought 60+ days ago** (3.8% response) unless the goal is reactivation, not conversion.
- **Test, don't assume:** hold out a random 10% of the shortlist as a control and measure the lift before rolling the rule out.

## What I could *not* compute — and why it matters

- **No true CPA/ROAS.** The file has no campaign cost or revenue, so no cost-effectiveness claim is made.
- **Single company, 2012–2014, cross-sectional data.** Behaviour may not transfer to another company or to today.
- **`Response` is acceptance of one campaign, not revenue.** The shortlist's higher mean spend ($1,065) softens that, but it is still not profit.
- **Correlation, not causation.** Prior acceptance predicts response; it does not prove that *causing* an acceptance (e.g. with a discount) creates a responder.

## How to run

```bash
# Notebook (needs pandas, matplotlib)
pip install pandas matplotlib
jupyter nbconvert --to notebook --execute notebooks/segmentation.ipynb --output segmentation.ipynb

# SQL (DuckDB reads the CSV directly, from the project root)
duckdb -c ".read sql/segmentation.sql"
```
