import duckdb
import numpy as np
import pandas as pd
from scipy import stats

con = duckdb.connect("zippto.duckdb")
rng = np.random.default_rng(42)
Z = 1.96

# ---------- 1. One row per assigned user (zeros included) ----------
users = con.sql("""
WITH night AS (
  SELECT customer_id, COUNT(*) AS night_orders, SUM(gmv) AS night_gmv,
         SUM(margin_before_store) AS night_margin
  FROM order_margin WHERE band = 'night' GROUP BY customer_id
), pre AS (
  SELECT customer_id, COUNT(*) AS pre_orders
  FROM orders_clean WHERE NOT since_launch GROUP BY customer_id
)
SELECT e.customer_id, e.experiment_group AS grp, c.city, c.signup_date,
       COALESCE(p.pre_orders, 0) AS pre_orders,
       COALESCE(n.night_orders, 0) AS night_orders,
       COALESCE(n.night_gmv, 0) AS night_gmv,
       COALESCE(n.night_margin, 0) AS night_margin
FROM read_csv('data/experiment_assignment.csv') e
JOIN read_csv('data/customers.csv') c USING (customer_id)
LEFT JOIN night n USING (customer_id)
LEFT JOIN pre p USING (customer_id)
""").df()
users["converted"] = (users.night_orders > 0).astype(int)
F = users[users.grp == "free_delivery"]
C = users[users.grp == "control"]

def diff_ci(a, b):
    d = a.mean() - b.mean()
    se = np.sqrt(a.var(ddof=1) / len(a) + b.var(ddof=1) / len(b))
    return d, d - Z * se, d + Z * se, stats.ttest_ind(a, b, equal_var=False).pvalue

def lift_ci(a, b, n=2000):
    a, b = a.to_numpy(), b.to_numpy()
    out = [rng.choice(a, len(a)).mean() / rng.choice(b, len(b)).mean() - 1 for _ in range(n)]
    return 100 * np.percentile(out, [2.5, 97.5])

# ---------- 2. Randomisation checks ----------
print("== RANDOMISATION ==")
print("users:", len(F), len(C), " SRM p =", round(stats.chisquare([len(F), len(C)]).pvalue, 3))
print("city split p =", round(stats.chi2_contingency(pd.crosstab(users.city, users.grp))[1], 3))
print("pre-launch orders/user: free", round(F.pre_orders.mean(), 3), "control", round(C.pre_orders.mean(), 3),
      " p =", round(stats.ttest_ind(F.pre_orders, C.pre_orders, equal_var=False).pvalue, 3))

# ---------- 3. Effects ----------
print("\n== EFFECTS (free minus control, night, since launch) ==")
rows = []
def add(metric, d, lo, hi, p, extra=""):
    rows.append((metric, d, lo, hi, p, extra))
    print(f"{metric:28s} diff={d:9.4f}  95% CI [{lo:9.4f}, {hi:9.4f}]  p={p:.2e} {extra}")

p1, p2 = F.converted.mean(), C.converted.mean()
se = np.sqrt(p1*(1-p1)/len(F) + p2*(1-p2)/len(C))
add("conversion (any night order)", p1 - p2, p1 - p2 - Z*se, p1 - p2 + Z*se,
    stats.chi2_contingency(pd.crosstab(users.grp, users.converted))[1])

d, lo, hi, p = diff_ci(F.night_orders, C.night_orders)
l_lo, l_hi = lift_ci(F.night_orders, C.night_orders)
add("night orders per user", d, lo, hi, p, f"lift {100*(F.night_orders.mean()/C.night_orders.mean()-1):.1f}% CI [{l_lo:.1f}, {l_hi:.1f}]%")

aov_f = F.night_gmv.sum() / F.night_orders.sum()
aov_c = C.night_gmv.sum() / C.night_orders.sum()
ords = con.sql("""SELECT e.experiment_group g, m.gmv FROM order_margin m
                  JOIN read_csv('data/experiment_assignment.csv') e USING (customer_id)
                  WHERE m.band='night'""").df()
d, lo, hi, p = diff_ci(ords[ords.g=="free_delivery"].gmv, ords[ords.g=="control"].gmv)
add("night AOV (per order)", d, lo, hi, p, f"free {aov_f:.1f} vs control {aov_c:.1f}")

d, lo, hi, p = diff_ci(F.night_margin, C.night_margin)
add("night margin per user (Rs)", d, lo, hi, p, "before fixed store cost")

# ---------- 4. Novelty effect: week by week ----------
print("\n== WEEKLY NIGHT ORDERS PER ASSIGNED USER ==")
wk = con.sql("""SELECT customer_id, (order_date - DATE '2026-09-28') // 7 AS wk, COUNT(*) AS n
                FROM order_margin WHERE band='night' GROUP BY ALL""").df()
mat = wk.pivot_table(index="customer_id", columns="wk", values="n", fill_value=0)
mat = users[["customer_id", "grp"]].merge(mat, left_on="customer_id", right_index=True, how="left").fillna(0)
weeks = [c for c in mat.columns if isinstance(c, (int, np.integer, float)) and c == c]
weekly = []
for w in sorted(weeks):
    f, c = mat[mat.grp == "free_delivery"][w], mat[mat.grp == "control"][w]
    d, lo, hi, p = diff_ci(f, c)
    weekly.append((int(w) + 1, f.mean(), c.mean(), 100*(f.mean()/c.mean()-1), lo, hi, p))
wdf = pd.DataFrame(weekly, columns=["week", "free_per_user", "control_per_user", "lift_pct", "diff_lo", "diff_hi", "p"])
print(wdf.round(4).to_string(index=False))
slope = stats.linregress(wdf.week, wdf.lift_pct)
print(f"\nlift trend: {slope.slope:.2f} pct-points per week (p={slope.pvalue:.4f})")

# ---------- 5. Save for the dashboard ----------
con.register("wdf", wdf)
con.execute("CREATE OR REPLACE TABLE exp_weekly AS SELECT * FROM wdf")
con.register("usr", users)
con.execute("CREATE OR REPLACE TABLE exp_users AS SELECT * FROM usr")