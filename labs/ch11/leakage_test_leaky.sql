-- Chapter 7: a leakage test. Recompute orders_90d for a sample of training rows straight from the order history,
-- counting only orders BEFORE the snapshot date. If the feature ever counted an order on or after that date, the
-- two numbers would differ.
WITH sample AS (
  SELECT customer_id, snapshot_date, orders_90d
  FROM gift_ml.lapse_training_leaky
  WHERE MOD(ABS(FARM_FINGERPRINT(customer_id || CAST(snapshot_date AS STRING))), 100) = 0
), recomputed AS (
  SELECT s.customer_id, s.snapshot_date, s.orders_90d,
         COUNTIF(o.event_time <  TIMESTAMP(s.snapshot_date)
                 AND o.event_time >= TIMESTAMP_SUB(TIMESTAMP(s.snapshot_date), INTERVAL 90 DAY)) AS orders_before,
         COUNTIF(o.event_time >= TIMESTAMP(s.snapshot_date)) AS orders_on_or_after
  FROM sample s
  LEFT JOIN gift_silver.orders o ON o.customer_id = s.customer_id AND o.event_type = 'placed'
  GROUP BY 1, 2, 3
)
SELECT COUNT(*) AS rows_checked,
       COUNTIF(orders_90d != orders_before) AS rows_that_disagree,
       SUM(orders_on_or_after) AS later_orders_the_feature_ignored
FROM recomputed;
