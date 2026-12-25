-- BONUS A. Do night users order more during the day too?
-- Per assigned user: day orders before launch (8 weeks) and since launch (8 weeks)
CREATE OR REPLACE TABLE user_day AS
WITH d AS (
  SELECT customer_id,
         COUNT(*) FILTER (WHERE NOT since_launch AND band = 'day') AS day_pre,
         COUNT(*) FILTER (WHERE since_launch AND band = 'day')     AS day_post,
         COUNT(*) FILTER (WHERE since_launch AND band = 'night')   AS night_post
  FROM orders_clean GROUP BY customer_id
)
SELECT e.customer_id, e.experiment_group,
       COALESCE(d.day_pre, 0)  AS day_pre,
       COALESCE(d.day_post, 0) AS day_post,
       COALESCE(d.night_post, 0) AS night_post,
       COALESCE(d.night_post, 0) > 0 AS night_user
FROM read_csv('data/experiment_assignment.csv') e
LEFT JOIN d USING (customer_id);

-- A1. Night users vs everyone else: day orders per user, before and after launch
SELECT night_user, COUNT(*) AS users,
       ROUND(AVG(day_pre), 3)  AS day_orders_pre,
       ROUND(AVG(day_post), 3) AS day_orders_post,
       ROUND(AVG(day_post) - AVG(day_pre), 3) AS change
FROM user_day GROUP BY night_user ORDER BY night_user;

-- A2. Experiment: does free night delivery change DAY orders? (randomised)
SELECT experiment_group, COUNT(*) AS users,
       ROUND(AVG(day_pre), 3) AS day_pre, ROUND(AVG(day_post), 3) AS day_post,
       ROUND(AVG(day_post) - AVG(day_pre), 3) AS change
FROM user_day GROUP BY experiment_group ORDER BY experiment_group;