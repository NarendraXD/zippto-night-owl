# Zippto Night Owl: analysis report

- **Repo:** https://github.com/NarendraXD/zippto-night-owl
- **Live dashboard:** https://zippto-night-owl23.streamlit.app/
- **CFO memo:** `CFO_MEMO.md`
- **Rebuild:** run `sql/01_clean.sql`, `03_margin.sql`, `04_questions_8_12.sql`, `05_margin_by_band.sql`
  with `python run.py <file>`, then `python experiment.py`, then `sql/06_export_dashboard.sql`.

## Summary
Night delivery loses **Rs 21.52 per order** after store costs (day orders earn **Rs 97.17**).
Each night order earns Rs 48.71 before store cost, but the fixed Rs 2,300 per store-night is
not covered: break-even is 47 orders per store-night against 32.7 actual. Free delivery
raised night orders per user by 14.9%, but the lift faded from +37% (week 1) to about 0% (week 8)
and cut margin per user by Rs 12.48. Recommendation: end free night delivery, keep night in
Bengaluru and Mumbai, pause it in Hyderabad and Gurugram.

## M1. Data quality
| Issue | Rows affected | Fix | Count before, after |
|---|---|---|---|
| Mixed time zones (UTC rows end in "Z", the rest are IST) | 102,224 | Converted UTC to IST (+5:30) before any dedup, night or launch logic | 102,224 UTC, then 0 |
| City spellings (13 variants of 4 cities) | 102,359 | Mapped to Bengaluru, Mumbai, Gurugram, Hyderabad | 13 spellings, then 4 |
| Duplicate rows (repeat copies of an order, some in a different time format) | 3,702 (3,579 orders + 123 refunds) | One row per order id, refunds deduped separately | 340,249, then 336,547 |
| Refunds stored as negative rows (ids end in "-R") | 10,005 | Joined to the parent order and stored as refund_amt; not counted as orders | 10,005 rows, then 0 separate rows |
| Cancelled orders | 8,661 | Excluded (analysis uses delivered orders only) | 326,542, then 317,881 |
| Test orders (`is_test`, GMV Rs 1) | 900 after dedup (917 raw) | Excluded | 317,881, then 316,981 |

**Result: 316,981 clean delivered orders.** Duplicates were removed before test orders, because 17
duplicate rows are test rows. Refunds are tied to the order's own time band, since refund rows
are stamped 6 hours after the order.

## M2. Unit economics
Net revenue = 22% x (GMV - discount) + delivery fee. Costs: rider cost by hour, Rs 7 packaging,
and Rs 2,300 per night-enabled store per night, including store-nights with no orders (16 stores x 56 nights = 896).

| Per order, since launch | GMV | Discount | Net revenue | Rider | Packaging | Margin before store | Margin after store |
|---|---|---|---|---|---|---|---|
| Day | 575.30 | 11.73 | 138.99 | 34.81 | 7.00 | 97.17 | 97.17 |
| Night | 475.08 | 10.84 | 113.71 | 58.00 | 7.00 | 48.71 | **-21.52** |

**Margin per order after store cost, by hour band and city (Rs)**
| Hour band | Bengaluru | Gurugram | Hyderabad | Mumbai | All |
|---|---|---|---|---|---|
| Night 00-04 | -1.77 | -50.65 | -52.14 | -9.41 | **-21.52** |
| Morning 04-10 | 98.01 | 97.75 | 97.38 | 97.36 | 97.65 |
| Midday 10-16 | 98.86 | 98.79 | 97.53 | 98.29 | 98.43 |
| Evening 16-22 | 97.25 | 98.38 | 98.04 | 97.77 | 97.75 |
| Late 22-24 | 88.85 | 90.26 | 91.37 | 90.41 | 90.02 |

**Are night orders margin-positive? Before the fixed store cost, yes (Rs 48.71). After it, no (-Rs 21.52).**
Break-even needs 47.2 orders per store-night; actual is 32.7. A sensitivity that also subtracts the
commission on refunded GMV gives Rs 45.87 (night) and Rs 94.88 (day) before store cost, so the conclusion holds.

## M3. The 12 questions
| # | Question | Answer | Query (full code in `sql/`) |
|---|---|---|---|
| 1 | Delivered orders after cleaning | **316,981** | `SELECT COUNT(*) FROM orders_clean;` |
| 2 | Net GMV by city since launch | 1. Bengaluru 32,123,771.74; 2. Mumbai 29,164,027.49; 3. Gurugram 17,017,372.66; 4. Hyderabad 16,815,852.52 | `SELECT city, SUM(gmv - refund_amt) FROM orders_clean WHERE since_launch GROUP BY city ORDER BY 2 DESC;` |
| 3 | Night share of orders | **16.89%** | `SELECT 100.0*COUNT(*) FILTER (WHERE band='night')/COUNT(*) FROM orders_clean WHERE since_launch;` |
| 4 | AOV night / day | **Night Rs 475.08, day Rs 575.30** | `SELECT band, AVG(gmv) FROM orders_clean WHERE since_launch GROUP BY band;` |
| 5 | On-time % night / day | **Night 80.31%, day 66.58%** | `SELECT band, 100.0*AVG((delivered_minutes<=promised_minutes)::INT) FROM orders_clean WHERE since_launch GROUP BY band;` |
| 6 | Contribution margin per order | **Night -Rs 21.52, day Rs 97.17** | `sql/03_margin.sql` (Q6: sum of margin_before_store minus night store cost, divided by orders) |
| 7 | City with most negative night margin | **Hyderabad (-Rs 52.14)**; Gurugram -50.65, Mumbai -9.41, Bengaluru -1.77 | `sql/03_margin.sql` (Q7: city margin minus that city's store cost) |
| 8 | Night repeat rate | **85.72%** (7,687 of 8,968 night customers placed 2+ night orders) | `sql/04_questions_8_12.sql` (Q8: count night orders per customer, share with 2 or more) |
| 9 | Refund rate (refunded GMV / GMV) | **Night 2.72%, day 1.81%** | `SELECT band, 100.0*SUM(refund_amt)/SUM(gmv) FROM order_margin GROUP BY band;` |
| 10 | Duplicate rows removed | **3,702** | `row_count` of the duplicate step in `dq_audit` (`sql/01_clean.sql`) |
| 11 | Raw rows with UTC timestamps | **102,224** | `SELECT COUNT(*) FROM raw_orders WHERE created_at LIKE '%Z';` |
| 12 | Experiment: night orders per assigned user | **Free 0.7467 vs control 0.6501, lift +14.85%** | `sql/04_questions_8_12.sql` (Q12: night orders divided by all assigned users, zeros included) |

Definitions chosen: Q8 counts night orders only; Q4 AOV uses gross GMV; Q6 follows the cost sheet and
does not deduct refunds (sensitivity shown above).

## M4. Experiment readout (free night delivery vs control)
**Randomisation check:** group sizes 21,098 vs 20,902 (p = 0.34), city mix (p = 0.49), pre-launch
orders per user 3.41 vs 3.41 (p = 0.83). The split looks properly random.

| Metric (free minus control) | Difference | 95% CI | p-value |
|---|---|---|---|
| Conversion (any night order) | +0.35 points | -0.43 to +1.14 | 0.38 (not significant) |
| Night orders per user | +0.097 (+14.9% lift) | 0.067 to 0.126 (lift 10.1% to 19.9%) | < 0.001 |
| Night AOV | +Rs 0.99 (475.5 vs 474.5) | -4.19 to +6.18 | 0.71 (not significant) |
| Night margin per user, before fixed store cost | **-Rs 12.48** | -14.16 to -10.80 | < 0.001 |

**Novelty effect:** weekly lift in night orders per user: +36.6%, +27.2%, +12.0%, +14.4%, +10.2%,
+12.5%, +7.5%, -0.03% (weeks 1 to 8). The trend is -4.3 points per week (p = 0.002), and week 8
shows no lift.

**Could the result be wrong?** The randomisation checks pass, but only eight weeks are observed, so the
fade could be noise or could reverse. Weekly tests are multiple comparisons (the trend test is the
more reliable evidence).Spillover to day orders is tested in Bonus A and shows no significant effect. The fixed store cost is excluded from
margin per user because it is the same in both groups.

## M5. Dashboard
Live at https://zippto-night-owl23.streamlit.app/ with filters for city, hour band, week and
experiment group. KPIs: orders, GMV, AOV, margin per order, repeat rate, on-time %. Tabs for trend,
city by hour band, drill-down (hour of day and stores) and the experiment. Night store cost is spread over each
city-week's night orders, so dashboard margins reconcile to Q6 (-21.52). The dashboard repeat rate
counts customers with 2 or more orders inside the current filter, so it differs from Q8 (night only).

# CFO memo: night delivery (midnight to 4 AM)

**To:** CFO | **Re:** Should Zippto keep night delivery and free night delivery

## Decision
1. **End the free-delivery promotion at night now.**
2. **Keep night delivery only in Bengaluru and Mumbai. Pause it in Hyderabad and Gurugram.**
3. Re-test in 4 weeks with a smaller number of stores per city (higher orders per store-night).

## Evidence
**1. Night loses money, but only because of fixed store cost.**
Night orders earn Rs 48.71 each before store cost, but Rs 2,300 per store per night
(896 store-nights) pushes the result to **-Rs 21.52 per order**, against **+Rs 97.17**
for day orders. Break-even is about 47 orders per store-night; actual is 32.7.
Total night loss in 8 weeks: about **Rs 0.63M**.

**2. Two cities cause most of the loss.**
Margin per night order: Hyderabad -Rs 52.14, Gurugram -Rs 50.65, Mumbai -Rs 9.41,
Bengaluru -Rs 1.77. Hyderabad and Gurugram account for about **Rs 0.53M (84%)** of the loss.

**3. Free delivery does not build a lasting habit.**
In the randomised test (21,098 free vs 20,902 control users, groups balanced), free delivery
raised night orders per user by 14.9% overall (95% CI 10% to 20%) but did not raise the share
of users ordering at night (p = 0.38) and left basket size unchanged (Rs 475). The lift
**fades from +37% in week 1 to about 0% by week 8**, a novelty effect. Margin per user is
**Rs 12.48 lower** (95% CI Rs 10.80 to 14.16).

## Risks
-  **Spillover:** night users' day orders did not rise or fall significant        (difference-in-differences -0.05 orders per user, p = 0.09), so night orders look largely incremental.
- **Store cost may not be fully avoidable** if staff or stores serve other purposes.
- **Only 8 weeks of data:** the fade could still reverse, and city differences may narrow.
- **Quality:** night refund rate is higher (2.72% vs 1.81%), though on-time is better (80% vs 67%).
- **Strategic:** pausing two cities may cost goodwill with their night users.

## M7. AI judgment
**Where AI helped:** profiling the data and spotting the planted issues, drafting the cleaning SQL,
the 12 queries, the margin build-up, the experiment script, the Streamlit app and the memo.

**How I checked it:**
- Counts reconcile: 340,249 - 3,702 - 10,005 - 8,661 - 900 = 316,981.
- Q1 matches the audit table; the night orders in the margin table (29,343 of 173,726) match Q3's 16.89%.
- City margins add up to the overall night loss (-Rs 631,513).
- Dashboard KPIs match my SQL answers when filtered to night (margin -21.52, on-time 80.3%).

**One place the AI was wrong:** the AI built the dashboard with Streamlit's built-in charts. They crashed
on my laptop because Windows Application Control blocked a compiled dependency (`rpds`, reached through
`altair`). The AI's code had worked in its own tests, so the fault only showed when I ran it locally. I reported
the exact error, the charts were switched to Plotly, and I re-ran the app to confirm every tab loads.

## Bonus A. Do night users also order more during the day?
No. Night users' day orders per user were 3.454 before launch and 3.439 after (-0.015), while other
users went from 3.399 to 3.437 (+0.038). The difference-in-differences is -0.053 (95% CI -0.114 to +0.008,
p = 0.09): a possible small cannibalisation, but not significant, and at most about 0.05 orders per user
against 3.27 night orders per night user. In the randomised test, free delivery did not change day orders
(+0.033, CI -0.026 to +0.091, p = 0.28). Night orders therefore look largely incremental.
Caveat: night users self-select, so the difference-in-differences is not causal.
Queries: `sql/07_bonus_day_spillover.sql`, `bonus_spillover.py`.

## Limitations and next steps
Not done: the 4-week night demand forecast and the ask-the-data chat. Eight weeks of data limit how
confidently the week-8 fade can be read as permanent.