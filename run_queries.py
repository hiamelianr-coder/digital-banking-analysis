import sqlite3, json, re
con = sqlite3.connect("data/neobank.db")
sql = open("queries.sql").read()
blocks = re.split(r"\n(?=-- Q\d+\.)", sql)
out = {}
for b in blocks:
    m = re.match(r"-- (Q\d+)\.", b.strip())
    if not m: continue
    q = m.group(1); body = b.strip()
    cur = con.execute(body)
    cols = [d[0] for d in cur.description]; rows = cur.fetchall()
    out[q] = {"columns": cols, "rows": rows}
    print("\n==", q, cols)
    for r in rows[:14]: print(r)
json.dump(out, open("results.json", "w"))
