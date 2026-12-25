# AI usage log

## 21 Dec
- AI helped profile the data and drafted `01_clean.sql`, `run.py` and the Q1-Q5 queries.
- My check: the audit counts reconcile (340,249 - 3,702 - 10,005 - 8,661 - 900 = 316,981).
- My check: Q1 matches the audit's final order count.
## 21 Dec (margin)
- AI drafted `03_margin.sql`. My check: store-nights = 16 stores x 56 nights = 896, which matches the cost sheet's rule.
- My check: night orders only come from night-enabled stores, so no store cost is missed.
- My check: the night share of order_margin (29,343 / 173,726) matches Q3's 16.89%.
"AI drafted experiment.py. My checks: weekly lifts agree with the Q12 headline (+14.85%), and user counts equal the assignment table (21,098 and 20,902).
- AI drafted the CFO memo from my query outputs. My check: city totals sum to the overall night loss (-Rs 631,513), and every figure in the memo matches the dashboard.
AI drafted the spillover analysis. My check: the SQL numbers match the Python output (3.454 → 3.439 for night users).