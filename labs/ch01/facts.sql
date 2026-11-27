-- Chapter 1: the retailer in numbers. Paste into the BigQuery console, or run with tools/run_sql.py.

-- The size of the business
SELECT
  COUNT(DISTINCT customer_id)                           AS customers_who_ordered,
  COUNT(*)                                              AS orders,
  ROUND(SUM(total_gbp))                                 AS sales_gbp,
  MIN(DATE(event_time))                                 AS first_order,
  MAX(DATE(event_time))                                 AS last_order
FROM gift_silver.orders
WHERE event_type = 'placed';

-- The year has a shape: sales by month
SELECT FORMAT_DATE('%Y-%m', DATE(event_time)) AS month,
       ROUND(SUM(total_gbp)) AS sales_gbp, COUNT(*) AS orders
FROM gift_silver.orders
WHERE event_type = 'placed'
GROUP BY month ORDER BY month;

-- Customers leave quietly: how many who bought in the first year bought nothing in the second?
WITH first_year AS (
  SELECT DISTINCT customer_id FROM gift_silver.orders
  WHERE event_type = 'placed'
    AND DATE(event_time) < DATE_ADD((SELECT MIN(DATE(event_time)) FROM gift_silver.orders), INTERVAL 12 MONTH)
), second_year AS (
  SELECT DISTINCT customer_id FROM gift_silver.orders
  WHERE event_type = 'placed'
    AND DATE(event_time) >= DATE_ADD((SELECT MIN(DATE(event_time)) FROM gift_silver.orders), INTERVAL 12 MONTH)
)
SELECT COUNT(*) AS bought_in_year_one,
       COUNTIF(s.customer_id IS NULL) AS nothing_in_year_two,
       ROUND(100 * SAFE_DIVIDE(COUNTIF(s.customer_id IS NULL), COUNT(*)), 1) AS percent_gone
FROM first_year f LEFT JOIN second_year s USING (customer_id);
