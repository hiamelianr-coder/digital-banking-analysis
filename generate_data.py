"""Generate a synthetic digital-bank dataset (customers + transactions) for a portfolio project.

All data is fictional. Patterns are built in on purpose so the SQL analysis has something to find:
- payday spikes around the 25th to the 1st,
- QRIS failure spike in September 2026 (simulated payment-gateway incident),
- referral customers retain better than paid-ads customers.
"""
import numpy as np
import pandas as pd
import sqlite3

rng = np.random.default_rng(42)
N_CUST = 5000
START, END = pd.Timestamp("2026-01-01"), pd.Timestamp("2026-11-30")

cities = ["Jakarta", "Surabaya", "Bandung", "Medan", "Semarang", "Makassar", "Yogyakarta", "Lainnya"]
city_p = [0.32, 0.12, 0.11, 0.08, 0.07, 0.06, 0.06, 0.18]
ages = ["18-24", "25-34", "35-44", "45+"]
age_p = [0.30, 0.40, 0.18, 0.12]
channels = ["Referral", "Social Ads", "Organic", "Partner"]
chan_p = [0.30, 0.35, 0.20, 0.15]
# monthly probability that an active customer churns, by acquisition channel
churn = {"Referral": 0.03, "Organic": 0.05, "Partner": 0.07, "Social Ads": 0.11}

signup = pd.to_datetime(rng.integers(pd.Timestamp("2025-06-01").value // 10**9,
                                     pd.Timestamp("2026-10-31").value // 10**9, N_CUST), unit="s").normalize()
customers = pd.DataFrame({
    "customer_id": [f"C{i:05d}" for i in range(1, N_CUST + 1)],
    "signup_date": signup,
    "age_group": rng.choice(ages, N_CUST, p=age_p),
    "city": rng.choice(cities, N_CUST, p=city_p),
    "acquisition_channel": rng.choice(channels, N_CUST, p=chan_p),
})

types = ["QRIS", "Transfer", "E-wallet Top-up", "Bill Payment", "Pulsa & Data"]
type_p_by_age = {
    "18-24": [0.45, 0.20, 0.20, 0.05, 0.10],
    "25-34": [0.36, 0.30, 0.15, 0.12, 0.07],
    "35-44": [0.25, 0.38, 0.10, 0.20, 0.07],
    "45+":   [0.15, 0.45, 0.05, 0.28, 0.07],
}
amount_params = {  # lognormal mean (log) and sigma, in IDR
    "QRIS": (np.log(45000), 0.7), "Transfer": (np.log(650000), 0.9),
    "E-wallet Top-up": (np.log(150000), 0.6), "Bill Payment": (np.log(320000), 0.6),
    "Pulsa & Data": (np.log(60000), 0.4),
}
base_fail = {"QRIS": 0.025, "Transfer": 0.012, "E-wallet Top-up": 0.010, "Bill Payment": 0.018, "Pulsa & Data": 0.008}

rows = []
days = pd.date_range(START, END, freq="D")
for c in customers.itertuples():
    active_from = max(c.signup_date, START)
    if active_from > END:
        continue
    intensity = rng.gamma(2.0, 0.35)  # avg transactions per day
    month_ptr = active_from
    churned_at = END + pd.Timedelta(days=1)
    m = active_from
    while m <= END:  # monthly churn draw
        if rng.random() < churn[c.acquisition_channel]:
            churned_at = m + pd.Timedelta(days=int(rng.integers(0, 28)))
            break
        m += pd.DateOffset(months=1)
    span = days[(days >= active_from) & (days < churned_at)]
    if len(span) == 0:
        continue
    payday = np.where((span.day >= 25) | (span.day <= 1), 1.6, 1.0)
    weekend = np.where(span.dayofweek >= 5, 1.15, 1.0)
    counts = rng.poisson(intensity * payday * weekend * 0.35)
    idx = np.repeat(np.arange(len(span)), counts)
    if len(idx) == 0:
        continue
    tdates = span[idx]
    ttypes = rng.choice(types, len(idx), p=type_p_by_age[c.age_group])
    for d, t in zip(tdates, ttypes):
        mu, sg = amount_params[t]
        amt = float(np.round(rng.lognormal(mu, sg), -2))
        if t == "Transfer" and ((d.day >= 25) or (d.day <= 1)):
            amt *= 1.4
        fail_p = base_fail[t]
        if t == "QRIS" and d.month == 9:
            fail_p = 0.09  # simulated gateway incident
        hour = int(np.clip(rng.normal(14 if t != "QRIS" else 13, 3.6), 0, 23))
        rows.append((c.customer_id, d + pd.Timedelta(hours=hour, minutes=int(rng.integers(0, 60))),
                     t, max(amt, 1000.0), "FAILED" if rng.random() < fail_p else "SUCCESS"))

tx = pd.DataFrame(rows, columns=["customer_id", "txn_time", "txn_type", "amount", "status"])
tx = tx.sort_values("txn_time").reset_index(drop=True)
tx.insert(0, "txn_id", [f"T{i:07d}" for i in range(1, len(tx) + 1)])

customers["signup_date"] = customers["signup_date"].dt.strftime("%Y-%m-%d")
tx["txn_time"] = tx["txn_time"].dt.strftime("%Y-%m-%d %H:%M:%S")
customers.to_csv("data/customers.csv", index=False)
tx.to_csv("data/transactions.csv", index=False)

con = sqlite3.connect("data/neobank.db")
customers.to_sql("customers", con, if_exists="replace", index=False)
tx.to_sql("transactions", con, if_exists="replace", index=False)
con.close()
print(len(customers), "customers,", len(tx), "transactions")
