-- Slim order-level table for the dashboard (since launch).
-- Night store cost is spread over each city-week's night orders, so margins add up.
COPY (
  WITH base AS (
    SELECT m.order_id, m.customer_id, m.city, o.store_id, m.order_date, m.hr,
           (m.order_date - DATE '2026-09-28') // 7 + 1 AS week,
           CASE WHEN m.hr < 4  THEN '1. night 00-04'
                WHEN m.hr < 10 THEN '2. morning 04-10'
                WHEN m.hr < 16 THEN '3. midday 10-16'
                WHEN m.hr < 22 THEN '4. evening 16-22'
                ELSE '5. late 22-24' END AS hour_band,
           m.band, m.gmv, m.refund_amt, m.margin_before_store,
           (o.delivered_minutes <= o.promised_minutes)::INT AS on_time
    FROM order_margin m
    JOIN orders_clean o USING (order_id)
  ), cost AS (
    SELECT city, (night_date - DATE '2026-09-28') // 7 + 1 AS week, SUM(store_cost) AS store_cost
    FROM store_night_cost GROUP BY ALL
  ), night_n AS (
    SELECT city, week, COUNT(*) AS n FROM base WHERE band = 'night' GROUP BY ALL
  )
  SELECT b.order_id, b.customer_id, b.city, b.store_id, b.order_date, b.week, b.hr,
         b.hour_band, b.band, e.experiment_group AS exp_group,
         b.gmv, b.refund_amt, b.gmv - b.refund_amt AS net_gmv,
         b.margin_before_store
           - CASE WHEN b.band = 'night' THEN c.store_cost / n.n ELSE 0 END AS margin,
         b.on_time
  FROM base b
  JOIN read_csv('data/experiment_assignment.csv') e USING (customer_id)
  LEFT JOIN cost c ON c.city = b.city AND c.week = b.week
  LEFT JOIN night_n n ON n.city = b.city AND n.week = b.week
) TO 'dashboard_data/orders_slim.parquet' (FORMAT PARQUET);

COPY (SELECT * FROM exp_weekly) TO 'dashboard_data/exp_weekly.csv' (HEADER, DELIMITER ',');

SELECT COUNT(*) AS exported_rows FROM read_parquet('dashboard_data/orders_slim.parquet');
SELECT band, ROUND(AVG(margin), 2) AS margin_per_order
FROM read_parquet('dashboard_data/orders_slim.parquet') GROUP BY band ORDER BY band;