-- Chapter 10: units sold per category per day. One row per category per day, zeros included.
CREATE OR REPLACE TABLE gift_ml.daily_units AS
WITH days AS (
  SELECT day FROM UNNEST(GENERATE_DATE_ARRAY('2024-11-04', '2026-11-13')) AS day
), cats AS (SELECT DISTINCT category FROM gift_silver.order_lines)
SELECT c.category, d.day, IFNULL(SUM(l.quantity), 0) AS units
FROM days d CROSS JOIN cats c
LEFT JOIN gift_silver.order_lines l ON l.category = c.category AND DATE(l.event_time) = d.day
GROUP BY c.category, d.day;

SELECT category, COUNT(*) AS days, SUM(units) AS units FROM gift_ml.daily_units GROUP BY category ORDER BY units DESC;
