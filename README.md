# Zippto Night Owl: should Zippto keep midnight-to-4 AM delivery?

**Live dashboard:** https://zippto-night-owl23.streamlit.app/
**Report:** [REPORT.pdf](REPORT.pdf) (source: [REPORT.md](REPORT.md))
**CFO memo:** [CFO_MEMO.md](CFO_MEMO.md)
**AI usage log:** [AI_LOG.md](AI_LOG.md)

## Findings
- **Night orders lose Rs 21.52 each** after store cost; day orders earn Rs 97.17. Before the fixed
  Rs 2,300 per store-night, a night order earns Rs 48.71, so the problem is store utilisation
  (break-even 47.2 orders per store-night vs 32.7 actual).
- **Hyderabad (-Rs 52.14) and Gurugram (-Rs 50.65)** drive about 84% of the night loss;
  Mumbai (-9.41) and Bengaluru (-1.77) are close to break-even.
- **Free night delivery** raised night orders per user by 14.9%, but the lift faded from +37% in
  week 1 to about 0% in week 8 and cut margin per user by Rs 12.48.
- **Night users do not order more or less during the day** (no significant spillover), so night
  orders look largely incremental.
- **Recommendation:** end free night delivery, keep night in Bengaluru and Mumbai, pause it in
  Hyderabad and Gurugram.

## Repository
| Path | What it does |
|---|---|
| `sql/01_clean.sql` | Cleaning: UTC to IST, city names, deduplication, refunds, test orders; writes an audit table |
| `sql/02_questions.sql` | Questions 1 to 5 |
| `sql/03_margin.sql` | Per-order margin, store-night cost (including empty store-nights), Q6 and Q7 |
| `sql/04_questions_8_12.sql` | Questions 8 to 12 |
| `sql/05_margin_by_band.sql` | Margin by hour band and city, build-up, refund sensitivity, break-even |
| `experiment.py` | Randomisation checks, effects with confidence intervals, novelty trend |
| `sql/06_export_dashboard.sql` | Exports the slim dataset used by the dashboard |
| `app.py` | Streamlit dashboard |
| `sql/07_bonus_day_spillover.sql`, `bonus_spillover.py` | Bonus: do night users order more during the day? |
| `run.py` | Runs a SQL file against `zippto.duckdb` and prints the results |

## Reproduce
The raw data is not committed. Put the dataset files (orders.csv, customers.csv, stores.csv,
experiment_assignment.csv, cost_rider_by_hour.csv, cost_sheet.json and others) in a `data/` folder.

```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python run.py sql/01_clean.sql
python run.py sql/02_questions.sql
python run.py sql/03_margin.sql
python run.py sql/04_questions_8_12.sql
python run.py sql/05_margin_by_band.sql
python experiment.py
python run.py sql/06_export_dashboard.sql
python run.py sql/07_bonus_day_spillover.sql
python bonus_spillover.py
streamlit run app.py
```

## Key definitions
- Night = orders placed 00:00 to 04:00 IST. Since launch = on or after 28 Sep 2026, 00:00 IST.
- Contribution margin per order = 22% x (GMV - discount) + delivery fee - rider cost by hour
  - Rs 7 packaging - night store cost (Rs 2,300 per night-enabled store per night, including nights
  with no orders).
- Experiment metrics are per assigned user, including users with no night orders.