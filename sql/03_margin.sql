-- Cost inputs (from cost_sheet.json)
CREATE OR REPLACE TABLE cost_params AS
SELECT 0.22 AS gross_margin, 7.0 AS packaging, 2300.0 AS night_store_cost;

-- Per-order margin (since launch only)
CREATE OR REPLACE TABLE order_margin AS
SELECT o.order_id, o.customer_id, o.city, o.band,
       hour(o.created_ist) AS hr,
       CAST(o.created_ist AS DATE) AS order_date,
       o.gmv, o.discount, o.delivery_fee, o.refund_amt,
       p.gross_margin * (o.gmv - o.discount) + o.delivery_fee AS net_revenue,
       r.rider_cost_per_order AS rider_cost,
       p.packaging AS packaging_cost,
       p.gross_margin * (o.gmv - o.discount) + o.delivery_fee
         - r.rider_cost_per_order - p.packaging AS margin_before_store
FROM orders_clean o
CROSS JOIN cost_params p
JOIN read_csv('data/cost_rider_by_hour.csv') r ON r.hour = hour(o.created_ist)
WHERE o.since_launch;

-- Store cost: every night-enabled store x every night since launch,
-- including store-nights with no orders
CREATE OR REPLACE TABLE store_night_cost AS
WITH nights AS (
  SELECT UNNEST(generate_series(
    DATE '2026-09-28',
    (SELECT MAX(order_date) FROM order_margin),
    INTERVAL 1 DAY))::DATE AS night_date
)
SELECT s.store_id, s.city, n.night_date, p.night_store_cost AS store_cost
FROM read_csv('data/stores.csv') s
CROSS JOIN nights n
CROSS JOIN cost_params p
WHERE s.night_enabled;

-- Sanity check: store-nights
SELECT COUNT(*) AS store_nights, COUNT(DISTINCT night_date) AS nights, COUNT(DISTINCT store_id) AS stores
FROM store_night_cost;

-- Q6. Contribution margin per order, night vs day
WITH night_cost AS (SELECT SUM(store_cost) AS c FROM store_night_cost)
SELECT band,
       COUNT(*) AS orders,
       ROUND((SUM(margin_before_store)
              - CASE WHEN band = 'night' THEN (SELECT c FROM night_cost) ELSE 0 END)
             / COUNT(*), 2) AS q6_margin_per_order
FROM order_margin
GROUP BY band
ORDER BY band;

-- Q7. Margin per night order by city
WITH city_cost AS (SELECT city, SUM(store_cost) AS c FROM store_night_cost GROUP BY city)
SELECT m.city,
       COUNT(*) AS night_orders,
       ROUND((SUM(m.margin_before_store) - MAX(c.c)) / COUNT(*), 2) AS q7_night_margin_per_order
FROM order_margin m
JOIN city_cost c USING (city)
WHERE m.band = 'night'
GROUP BY m.city
ORDER BY q7_night_margin_per_order;