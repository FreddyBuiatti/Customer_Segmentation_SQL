-- ============================================================================
-- Customer Segmentation: Who Responds to Campaigns?
-- SQL analysis of the Customer Personality Analysis dataset (2,240 customers)
--
-- Run from the project root with DuckDB:
--   duckdb -c ".read sql/segmentation.sql"
-- (DuckDB also reads the same file in PostgreSQL with minor dialect changes;
--  see the notes at the bottom.)
--
-- Cleaning, applied once in the `customers` view so every question below
-- uses the same definitions:
--   * File is TAB-separated; Income is missing for 24 customers (1.1%) and
--     stays NULL, so AVG(Income) simply excludes them.
--   * Total_Spent = sum of the six product-spend columns.
--   * Prior_Accepted = number of earlier campaigns accepted (AcceptedCmp1-5).
--   * Age = 2014 - Year_Birth (data current 2014-07-01). Three customers were
--     born in 1893/1899/1900 (age 114+) — implausible, so Age is NULL for
--     Year_Birth < 1940; they are still counted in every other question.
--   * Recency_Band: 0-14 / 15-30 / 31-60 / 61-90 / 91+ days.
--   * Main_Channel: the channel with the most purchases
--     (Web / Catalogue / Store); ties go to Store, then Web.
-- ============================================================================

CREATE OR REPLACE VIEW customers AS
SELECT
    ID,
    Year_Birth,
    CASE WHEN Year_Birth < 1940 THEN NULL ELSE 2014 - Year_Birth END AS Age,
    Education,
    Marital_Status,
    Income,
    Kidhome,
    Teenhome,
    CAST(Dt_Customer AS DATE) AS Dt_Customer,
    Recency,
    CASE
        WHEN Recency <= 14 THEN '0-14 days'
        WHEN Recency <= 30 THEN '15-30 days'
        WHEN Recency <= 60 THEN '31-60 days'
        WHEN Recency <= 90 THEN '61-90 days'
        ELSE '91+ days'
    END AS Recency_Band,
    MntWines + MntFruits + MntMeatProducts + MntFishProducts
        + MntSweetProducts + MntGoldProds AS Total_Spent,
    NumDealsPurchases,
    NumWebPurchases,
    NumCatalogPurchases,
    NumStorePurchases,
    NumWebVisitsMonth,
    AcceptedCmp1 + AcceptedCmp2 + AcceptedCmp3 + AcceptedCmp4 + AcceptedCmp5
        AS Prior_Accepted,
    CASE
        WHEN NumStorePurchases >= GREATEST(NumWebPurchases, NumCatalogPurchases) THEN 'Store'
        WHEN NumWebPurchases >= NumCatalogPurchases THEN 'Web'
        ELSE 'Catalogue'
    END AS Main_Channel,
    Complain,
    Response
FROM read_csv('data/marketing_campaign.csv', sep = '\t', header = true);

-- ---------------------------------------------------------------------------
-- Q1. Overall response rate and spend per customer (the base rate)
-- ---------------------------------------------------------------------------
SELECT
    COUNT(*) AS customers,
    SUM(Response) AS responders,
    ROUND(100.0 * AVG(Response), 2) AS response_rate_pct,
    ROUND(AVG(Total_Spent), 2) AS mean_total_spent_usd,
    ROUND(SUM(Total_Spent), 0) AS total_spent_usd,
    ROUND(AVG(Recency), 2) AS mean_recency_days,
    ROUND(AVG(Income), 2) AS mean_income_usd
FROM customers;

-- ---------------------------------------------------------------------------
-- Q2. Response rate by prior campaign acceptance — the strongest signal
-- ---------------------------------------------------------------------------
SELECT
    Prior_Accepted AS campaigns_accepted_before,
    COUNT(*) AS customers,
    SUM(Response) AS responders,
    ROUND(100.0 * AVG(Response), 2) AS response_rate_pct,
    ROUND(AVG(Total_Spent), 2) AS mean_total_spent_usd
FROM customers
GROUP BY Prior_Accepted
ORDER BY Prior_Accepted;

SELECT
    CASE WHEN Prior_Accepted >= 1 THEN 'Accepted >= 1 earlier campaign'
         ELSE 'Accepted none' END AS prior_acceptance,
    COUNT(*) AS customers,
    SUM(Response) AS responders,
    ROUND(100.0 * AVG(Response), 2) AS response_rate_pct
FROM customers
GROUP BY prior_acceptance
ORDER BY response_rate_pct DESC;

-- ---------------------------------------------------------------------------
-- Q3. Response rate by recency band (days since last purchase)
-- ---------------------------------------------------------------------------
SELECT
    Recency_Band,
    COUNT(*) AS customers,
    SUM(Response) AS responders,
    ROUND(100.0 * AVG(Response), 2) AS response_rate_pct,
    ROUND(AVG(Total_Spent), 2) AS mean_total_spent_usd
FROM customers
GROUP BY Recency_Band
ORDER BY MIN(Recency);

-- ---------------------------------------------------------------------------
-- Q4. Average spend and income: responders vs non-responders
-- ---------------------------------------------------------------------------
SELECT
    CASE WHEN Response = 1 THEN 'Responder' ELSE 'Non-responder' END AS group_label,
    COUNT(*) AS customers,
    ROUND(AVG(Total_Spent), 2) AS mean_total_spent_usd,
    ROUND(MEDIAN(Total_Spent), 2) AS median_total_spent_usd,
    ROUND(AVG(Income), 2) AS mean_income_usd,
    ROUND(MEDIAN(Income), 2) AS median_income_usd,
    ROUND(AVG(Recency), 2) AS mean_recency_days
FROM customers
GROUP BY group_label
ORDER BY group_label DESC;

-- ---------------------------------------------------------------------------
-- Q5. Response rate and spend by channel mix (main purchase channel)
-- ---------------------------------------------------------------------------
SELECT
    Main_Channel,
    COUNT(*) AS customers,
    SUM(Response) AS responders,
    ROUND(100.0 * AVG(Response), 2) AS response_rate_pct,
    ROUND(AVG(Total_Spent), 2) AS mean_total_spent_usd,
    ROUND(AVG(NumWebVisitsMonth), 2) AS mean_web_visits_per_month
FROM customers
GROUP BY Main_Channel
ORDER BY response_rate_pct DESC;

-- ---------------------------------------------------------------------------
-- Q6. Targeting shortlist: prior acceptance + bought in the last 60 days
--     Rule: Prior_Accepted >= 1 AND Recency <= 60, ranked by Total_Spent.
--     First the size and expected response rate of the whole shortlist,
--     then the top 20 customers to contact first.
-- ---------------------------------------------------------------------------
SELECT
    COUNT(*) AS shortlist_size,
    SUM(Response) AS responders_in_shortlist,
    ROUND(100.0 * AVG(Response), 2) AS expected_response_rate_pct,
    ROUND(100.0 * SUM(Response) / 334.0, 1) AS pct_of_all_responders,
    ROUND(AVG(Total_Spent), 2) AS mean_total_spent_usd
FROM customers
WHERE Prior_Accepted >= 1 AND Recency <= 60;

SELECT
    ID,
    Age,
    Education,
    Total_Spent,
    Prior_Accepted,
    Recency,
    Main_Channel,
    Response
FROM customers
WHERE Prior_Accepted >= 1 AND Recency <= 60
ORDER BY Total_Spent DESC
LIMIT 20;

-- ============================================================================
-- PostgreSQL notes: replace read_csv(...) with a COPY into a staging table,
-- strptime(...) with TO_DATE(Dt_Customer, 'DD-MM-YYYY'), and
-- MEDIAN(...) with PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ...).
-- GREATEST, CASE, CTEs and window functions work the same.
-- ============================================================================
