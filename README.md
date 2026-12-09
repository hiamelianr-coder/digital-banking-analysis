# Digital Banking Transaction Analysis

An end-to-end data analysis project on a digital bank's customer and transaction data, using **SQL (SQLite)** for analysis and an **interactive dashboard** for presenting the findings.

> The dataset is **synthetic** (generated with `generate_data.py`) and modelled on typical digital-banking behaviour. It contains no real customer data.

## Business questions

1. How large is the business, and how reliable are transactions?
2. Is the active user base growing?
3. Which features are used most, and which bring the most value?
4. Are there incidents in transaction failures?
5. Does payday change customer behaviour?
6. Which acquisition channel brings the most loyal customers?
7. How well do monthly cohorts retain?
8. How do feature preferences differ by age group?
9. When are the peak hours?
10. How concentrated is customer value?

## Dataset

| Table | Rows | Columns |
| --- | --- | --- |
| `customers` | 5,000 | customer_id, signup_date, age_group, city, acquisition_channel |
| `transactions` | 259,862 | txn_id, customer_id, txn_time, txn_type, amount, status |

Period: January to November 2026. Transaction types: QRIS, Transfer, E-wallet Top-up, Bill Payment, Pulsa & Data.

## SQL techniques used

- Aggregation with `GROUP BY`, conditional aggregation (`CASE WHEN` inside `SUM` / `AVG`)
- `JOIN` between customers and transactions
- CTEs (`WITH`) for multi-step logic (payday windows, cohorts)
- Window functions: `SUM() OVER ()` for shares, `SUM() OVER (PARTITION BY …)`, `NTILE(4)` for value segmentation
- Date handling with `strftime` for monthly trends and cohort indexing

All queries are in [`queries.sql`](queries.sql).

## Key findings

| # | Finding | Recommendation |
| --- | --- | --- |
| 1 | **Transfers** are 30% of transactions but **~77% of value**. QRIS is the most frequent (34%) but only ~4% of value. | Prioritise transfer reliability; use QRIS for daily engagement. |
| 2 | In the **payday window (25th to 1st)** daily transactions are **+64%** and daily value is **2.1×** other days. | Time promos and scale system capacity around payday. |
| 3 | **QRIS failure rate jumped from ~2.5% to 9.1% in September 2026**, while other types stayed flat. | Alert when a type's failure rate exceeds 2× its baseline. |
| 4 | **76.6%** of referral customers were still active in November vs **38.5%** from social ads. | Shift acquisition budget toward referral programmes. |
| 5 | The **top 25%** of customers generate **62.8%** of transaction value. | Build retention perks for high-value customers. |
| 6 | Customers aged 18–24 use QRIS for 45% of transactions; customers 45+ rely mostly on transfers and bill payments. | Tailor in-app features and campaigns by age segment. |

Monthly active users grew **43%** from January (2,256) to October (3,236).

## How to run

```bash
pip install pandas numpy
python generate_data.py      # creates data/customers.csv, data/transactions.csv, data/neobank.db
python run_queries.py        # runs queries.sql and saves results.json
```

Open `data/neobank.db` in **DB Browser for SQLite** (free) to run each query yourself, and open `dashboard.html` in a browser to see the dashboard.

## Files

| File | Purpose |
| --- | --- |
| `generate_data.py` | Generates the synthetic dataset |
| `queries.sql` | 10 analysis queries with comments |
| `run_queries.py` | Runs all queries and exports results |
| `results.json` | Query results used by the dashboard |
| `dashboard.html` | Interactive dashboard (Chart.js) |
| `data/` | CSV files and SQLite database |

---
Author: **Amelia Nurvita Rahma Rani** · hi.amelianr@gmail.com
