-- =====================================================================
-- Digital Banking Transaction Analysis (SQLite)
-- Dataset: customers (5,000) + transactions (Jan–Nov 2026), synthetic
-- Author: Amelia Nurvita Rahma Rani
-- =====================================================================

-- Q1. KPI overview: how big is the business?
SELECT
  (SELECT COUNT(*) FROM customers)                                        AS total_customers,
  COUNT(DISTINCT CASE WHEN status = 'SUCCESS' THEN customer_id END)       AS transacting_customers,
  COUNT(*)                                                                AS total_transactions,
  ROUND(SUM(CASE WHEN status = 'SUCCESS' THEN amount END) / 1e9, 2)       AS success_value_billion_idr,
  ROUND(100.0 * AVG(status = 'SUCCESS'), 2)                               AS success_rate_pct
FROM transactions;

-- Q2. Monthly active users (MAU) and transaction value trend
SELECT
  strftime('%Y-%m', txn_time)                                  AS month,
  COUNT(DISTINCT customer_id)                                  AS mau,
  COUNT(*)                                                     AS transactions,
  ROUND(SUM(CASE WHEN status = 'SUCCESS' THEN amount END) / 1e9, 2) AS value_billion_idr
FROM transactions
GROUP BY month
ORDER BY month;

-- Q3. Transaction mix: which features are used most, and which bring the most value?
SELECT
  txn_type,
  COUNT(*)                                                         AS transactions,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)               AS share_of_txn_pct,
  ROUND(SUM(CASE WHEN status = 'SUCCESS' THEN amount END) / 1e9, 2) AS value_billion_idr,
  ROUND(AVG(amount))                                               AS avg_ticket_idr
FROM transactions
GROUP BY txn_type
ORDER BY transactions DESC;

-- Q4. Failure rate by type per month (data-quality / incident monitoring)
SELECT
  strftime('%Y-%m', txn_time)                       AS month,
  txn_type,
  ROUND(100.0 * AVG(status = 'FAILED'), 2)          AS failure_rate_pct
FROM transactions
GROUP BY month, txn_type
ORDER BY month, txn_type;

-- Q5. Payday effect: do customers transact more between the 25th and the 1st?
WITH daily AS (
  SELECT date(txn_time) AS d,
         CAST(strftime('%d', txn_time) AS INTEGER) AS dom,
         COUNT(*) AS txn,
         SUM(CASE WHEN status = 'SUCCESS' THEN amount END) AS value
  FROM transactions
  GROUP BY d
)
SELECT
  CASE WHEN dom >= 25 OR dom = 1 THEN 'Payday window (25th-1st)' ELSE 'Other days' END AS period,
  ROUND(AVG(txn))            AS avg_daily_transactions,
  ROUND(AVG(value) / 1e6, 1) AS avg_daily_value_million_idr
FROM daily
GROUP BY period;

-- Q6. Retention by acquisition channel
-- Customers who signed up before Sept 2026: how many still transacted in November?
WITH cohort AS (
  SELECT customer_id, acquisition_channel
  FROM customers
  WHERE signup_date < '2026-09-01'
),
nov_active AS (
  SELECT DISTINCT customer_id
  FROM transactions
  WHERE txn_time >= '2026-11-01' AND status = 'SUCCESS'
)
SELECT
  c.acquisition_channel,
  COUNT(*)                                                     AS customers,
  SUM(n.customer_id IS NOT NULL)                               AS active_in_nov,
  ROUND(100.0 * SUM(n.customer_id IS NOT NULL) / COUNT(*), 1)  AS retention_pct
FROM cohort c
LEFT JOIN nov_active n ON n.customer_id = c.customer_id
GROUP BY c.acquisition_channel
ORDER BY retention_pct DESC;

-- Q7. Cohort retention (first-transaction month -> % still active N months later)
WITH first_txn AS (
  SELECT customer_id, MIN(strftime('%Y-%m', txn_time)) AS cohort_month
  FROM transactions GROUP BY customer_id
),
activity AS (
  SELECT DISTINCT t.customer_id, f.cohort_month,
         (CAST(strftime('%Y', t.txn_time) AS INT) - CAST(substr(f.cohort_month,1,4) AS INT)) * 12
       + (CAST(strftime('%m', t.txn_time) AS INT) - CAST(substr(f.cohort_month,6,2) AS INT)) AS month_n
  FROM transactions t JOIN first_txn f USING (customer_id)
)
SELECT cohort_month,
       COUNT(DISTINCT CASE WHEN month_n = 0 THEN customer_id END) AS cohort_size,
       CASE WHEN cohort_month <= '2026-10' THEN
         ROUND(100.0 * COUNT(DISTINCT CASE WHEN month_n = 1 THEN customer_id END)
               / COUNT(DISTINCT CASE WHEN month_n = 0 THEN customer_id END), 1) END AS m1_pct,
       -- NULL = cohort is too new to measure month 3 yet
       CASE WHEN cohort_month <= '2026-08' THEN
         ROUND(100.0 * COUNT(DISTINCT CASE WHEN month_n = 3 THEN customer_id END)
               / COUNT(DISTINCT CASE WHEN month_n = 0 THEN customer_id END), 1) END AS m3_pct
FROM activity
GROUP BY cohort_month
ORDER BY cohort_month;

-- Q8. Feature preference by age group (share of each transaction type)
SELECT
  c.age_group,
  t.txn_type,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY c.age_group), 1) AS share_pct
FROM transactions t
JOIN customers c USING (customer_id)
GROUP BY c.age_group, t.txn_type
ORDER BY c.age_group, share_pct DESC;

-- Q9. Peak hours (for system capacity and promo timing)
SELECT CAST(strftime('%H', txn_time) AS INTEGER) AS hour, COUNT(*) AS transactions
FROM transactions
GROUP BY hour
ORDER BY hour;

-- Q10. Customer value segmentation with NTILE (window function)
WITH cust_value AS (
  SELECT customer_id, SUM(amount) AS total_value, COUNT(*) AS txn
  FROM transactions
  WHERE status = 'SUCCESS'
  GROUP BY customer_id
),
seg AS (
  SELECT *, NTILE(4) OVER (ORDER BY total_value DESC) AS quartile FROM cust_value
)
SELECT
  CASE quartile WHEN 1 THEN 'Top 25%' WHEN 2 THEN 'Upper-mid 25%' WHEN 3 THEN 'Lower-mid 25%' ELSE 'Bottom 25%' END AS segment,
  COUNT(*)                                              AS customers,
  ROUND(AVG(txn))                                       AS avg_transactions,
  ROUND(100.0 * SUM(total_value) / (SELECT SUM(total_value) FROM cust_value), 1) AS share_of_value_pct
FROM seg
GROUP BY quartile
ORDER BY quartile;
