-- Q1. Delivered orders after cleaning (16 weeks)
SELECT COUNT(*) AS q1_delivered_orders FROM orders_clean;

-- Q2. Net GMV by city since launch, ranked
SELECT RANK() OVER (ORDER BY SUM(gmv - refund_amt) DESC) AS city_rank,
       city,
       ROUND(SUM(gmv - refund_amt), 2) AS q2_net_gmv
FROM orders_clean
WHERE since_launch
GROUP BY city
ORDER BY city_rank;

-- Q3. Night share of orders since launch
SELECT ROUND(100.0 * COUNT(*) FILTER (WHERE band = 'night') / COUNT(*), 2) AS q3_night_share_pct
FROM orders_clean
WHERE since_launch;

-- Q4 and Q5. AOV and on-time % by band since launch
SELECT band,
       ROUND(AVG(gmv), 2) AS q4_aov,
       ROUND(100.0 * AVG((delivered_minutes <= promised_minutes)::INT), 2) AS q5_on_time_pct
FROM orders_clean
WHERE since_launch
GROUP BY band
ORDER BY band;