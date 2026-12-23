-- Q8. Night repeat rate: customers with a night order since launch who placed 2+ night orders
WITH n AS (
  SELECT customer_id, COUNT(*) AS night_orders
  FROM order_margin WHERE band = 'night' GROUP BY customer_id
)
SELECT COUNT(*) AS night_customers,
       COUNT(*) FILTER (WHERE night_orders >= 2) AS repeaters,
       ROUND(100.0 * COUNT(*) FILTER (WHERE night_orders >= 2) / COUNT(*), 2) AS q8_night_repeat_pct
FROM n;

-- Q9. Refund rate: refunded GMV as % of GMV, by band, since launch
SELECT band,
       ROUND(100.0 * SUM(refund_amt) / SUM(gmv), 2) AS q9_refund_rate_pct
FROM order_margin
GROUP BY band
ORDER BY band;

-- Q10. Duplicate order rows removed
SELECT row_count AS q10_duplicate_rows_removed FROM dq_audit WHERE step = 4;

-- Q11. Raw rows with UTC timestamps
SELECT row_count AS q11_utc_rows FROM dq_audit WHERE step = 2;

-- Q12. Experiment: night orders per assigned user since launch
WITH users AS (
  SELECT experiment_group, COUNT(*) AS users
  FROM read_csv('data/experiment_assignment.csv') GROUP BY experiment_group
), n AS (
  SELECT e.experiment_group, COUNT(*) AS night_orders
  FROM order_margin m
  JOIN read_csv('data/experiment_assignment.csv') e USING (customer_id)
  WHERE m.band = 'night'
  GROUP BY e.experiment_group
), r AS (
  SELECT u.experiment_group, u.users, n.night_orders,
         n.night_orders * 1.0 / u.users AS orders_per_user
  FROM users u JOIN n USING (experiment_group)
)
SELECT f.users AS free_users, c.users AS control_users,
       ROUND(f.orders_per_user, 4) AS free_orders_per_user,
       ROUND(c.orders_per_user, 4) AS control_orders_per_user,
       ROUND(100.0 * (f.orders_per_user / c.orders_per_user - 1), 2) AS q12_lift_pct
FROM r f, r c
WHERE f.experiment_group = 'free_delivery' AND c.experiment_group = 'control';