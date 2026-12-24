-- Margin per order by hour band x city (since launch)
-- Night store cost is allocated to the night band, by city.
CREATE OR REPLACE TABLE margin_band_city AS
WITH banded AS (
  SELECT city, order_id,
         CASE WHEN hr < 4  THEN '1. night 00-04'
              WHEN hr < 10 THEN '2. morning 04-10'
              WHEN hr < 16 THEN '3. midday 10-16'
              WHEN hr < 22 THEN '4. evening 16-22'
              ELSE '5. late 22-24' END AS hour_band,
         margin_before_store, refund_amt
  FROM order_margin
), store AS (
  SELECT city, SUM(store_cost) AS store_cost FROM store_night_cost GROUP BY city
)
SELECT b.city, b.hour_band,
       COUNT(*) AS orders,
       SUM(b.margin_before_store) AS margin_before_store,
       CASE WHEN b.hour_band LIKE '1.%' THEN MAX(s.store_cost) ELSE 0 END AS store_cost,
       SUM(b.refund_amt) AS refunded_gmv
FROM banded b JOIN store s USING (city)
GROUP BY b.city, b.hour_band;

-- M2 main table: contribution margin per order
SELECT city, hour_band, orders,
       ROUND((margin_before_store - store_cost) / orders, 2) AS margin_per_order
FROM margin_band_city
ORDER BY city, hour_band;

-- All cities together
SELECT hour_band, SUM(orders) AS orders,
       ROUND((SUM(margin_before_store) - SUM(store_cost)) / SUM(orders), 2) AS margin_per_order
FROM margin_band_city
GROUP BY hour_band ORDER BY hour_band;

-- Margin build-up per order, night vs day (waterfall for the report)
SELECT band,
       ROUND(AVG(gmv), 2) AS gmv,
       ROUND(AVG(discount), 2) AS discount,
       ROUND(AVG(net_revenue), 2) AS net_revenue,
       ROUND(AVG(rider_cost), 2) AS rider,
       ROUND(AVG(packaging_cost), 2) AS packaging,
       ROUND(AVG(margin_before_store), 2) AS margin_before_store
FROM order_margin GROUP BY band ORDER BY band;

-- Refund sensitivity: also subtract the commission lost on refunded GMV (22%)
SELECT band,
       ROUND(AVG(margin_before_store), 2) AS before_refunds,
       ROUND(AVG(margin_before_store - 0.22 * refund_amt), 2) AS after_refunds
FROM order_margin GROUP BY band ORDER BY band;

-- Break-even: night orders per store-night needed to cover the Rs 2,300
SELECT ROUND(2300 / AVG(margin_before_store), 1) AS breakeven_orders_per_store_night,
       ROUND(COUNT(*) / 896.0, 1) AS actual_orders_per_store_night
FROM order_margin WHERE band = 'night';