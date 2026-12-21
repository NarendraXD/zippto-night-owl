-- 1. Raw load
CREATE OR REPLACE TABLE raw_orders AS
SELECT * FROM read_csv('data/orders.csv', header=true, types={'created_at':'VARCHAR'});

-- 2. Time zone, city names, refund ids
CREATE OR REPLACE TABLE std_orders AS
SELECT * REPLACE (
         regexp_replace(order_id, '-R$', '') AS order_id,
         CASE lower(trim(city))
           WHEN 'bengaluru' THEN 'Bengaluru' WHEN 'bangalore' THEN 'Bengaluru' WHEN 'blr' THEN 'Bengaluru'
           WHEN 'mumbai' THEN 'Mumbai' WHEN 'bombay' THEN 'Mumbai'
           WHEN 'gurugram' THEN 'Gurugram' WHEN 'gurgaon' THEN 'Gurugram'
           WHEN 'hyderabad' THEN 'Hyderabad' WHEN 'hyd' THEN 'Hyderabad'
         END AS city),
       CASE WHEN created_at LIKE '%Z'
            THEN strptime(created_at, '%Y-%m-%dT%H:%M:%SZ') + INTERVAL 330 MINUTE
            ELSE strptime(created_at, '%Y-%m-%d %H:%M:%S') END AS created_ist
FROM raw_orders;

-- 3. Deduplicate (refund and order rows separately)
CREATE OR REPLACE TABLE dedup_orders AS
SELECT * FROM std_orders
QUALIFY row_number() OVER (
  PARTITION BY order_id, (status = 'REFUNDED')
  ORDER BY source_system, created_at) = 1;

-- 4. Final table: delivered, non-test, one row per order
CREATE OR REPLACE TABLE orders_clean AS
WITH refunds AS (
  SELECT order_id, -SUM(gmv) AS refund_amt
  FROM dedup_orders WHERE status = 'REFUNDED' GROUP BY order_id
)
SELECT o.*,
       COALESCE(r.refund_amt, 0) AS refund_amt,
       CASE WHEN hour(o.created_ist) < 4 THEN 'night' ELSE 'day' END AS band,
       o.created_ist >= TIMESTAMP '2026-09-28 00:00:00' AS since_launch
FROM dedup_orders o
LEFT JOIN refunds r USING (order_id)
WHERE o.status = 'DELIVERED' AND NOT o.is_test;

-- 5. Audit trail for the report (M1)
CREATE OR REPLACE TABLE dq_audit AS
SELECT 1 AS step, 'raw rows' AS item, COUNT(*) AS row_count FROM raw_orders
UNION ALL SELECT 2, 'UTC rows converted to IST', COUNT(*) FROM raw_orders WHERE created_at LIKE '%Z'
UNION ALL SELECT 3, 'rows with non-standard city name', COUNT(*) FROM raw_orders
  WHERE city NOT IN ('Bengaluru','Mumbai','Gurugram','Hyderabad')
UNION ALL SELECT 4, 'duplicate rows removed', (SELECT COUNT(*) FROM std_orders) - (SELECT COUNT(*) FROM dedup_orders)
UNION ALL SELECT 5, 'refund rows folded into parent order', COUNT(*) FROM dedup_orders WHERE status = 'REFUNDED'
UNION ALL SELECT 6, 'cancelled rows excluded', COUNT(*) FROM dedup_orders WHERE status = 'CANCELLED' AND NOT is_test
UNION ALL SELECT 7, 'test rows excluded', COUNT(*) FROM dedup_orders WHERE is_test
UNION ALL SELECT 8, 'final clean delivered orders', COUNT(*) FROM orders_clean
ORDER BY step;