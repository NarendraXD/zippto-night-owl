import duckdb
import numpy as np
from scipy import stats

con = duckdb.connect("zippto.duckdb")
d = con.sql("SELECT * FROM user_day").df()

def diff(a, b, label):
    est = a.mean() - b.mean()
    se = np.sqrt(a.var() / len(a) + b.var() / len(b))
    p = stats.ttest_ind(a, b, equal_var=False).pvalue
    print(f"{label}: {est:.4f}  95% CI [{est - 1.96*se:.4f}, {est + 1.96*se:.4f}]  p={p:.3f}")

F = d[d.experiment_group == "free_delivery"]
C = d[d.experiment_group == "control"]
diff(F.day_post, C.day_post, "Experiment: day orders per user, free minus control")

N = d[d.night_user]
O = d[~d.night_user]
diff(N.day_post - N.day_pre, O.day_post - O.day_pre, "Difference-in-differences: night users vs others")
print("night users:", len(N), "share of users:", round(len(N) / len(d), 3))
print("night orders per night user:", round(N.night_post.mean(), 2))