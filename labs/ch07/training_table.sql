-- Chapter 7: the training table. One row per active customer per weekly snapshot: the label from lapse_entities,
-- and every feature as it was known ON the snapshot date (feature_timestamp = snapshot_date), never later.
CREATE SCHEMA IF NOT EXISTS gift_ml OPTIONS (location = 'europe-west2');

CREATE OR REPLACE TABLE gift_ml.lapse_training AS
SELECT
  e.customer_id, e.snapshot_date, e.lapsed,
  p.country, p.loyalty_tier, p.email_opt_in, p.tenure_days,
  o.orders_30d, o.orders_90d, o.orders_lifetime, o.spend_90d_gbp, o.avg_order_value_90d_gbp,
  o.days_since_last_order, o.return_rate_180d, o.distinct_categories_90d,
  g.sessions_7d, g.sessions_30d, g.active_days_30d, g.product_views_30d, g.add_to_cart_30d, g.searches_30d,
  g.days_since_last_visit,
  s.tickets_90d, s.complaints_90d, s.open_tickets, s.avg_resolution_hours_90d, s.days_since_last_ticket
FROM gift_gold.lapse_entities e
JOIN gift_gold.customer_profile_features p ON p.customer_id = e.customer_id AND p.feature_timestamp = TIMESTAMP(e.snapshot_date)
JOIN gift_gold.order_features o            ON o.customer_id = e.customer_id AND o.feature_timestamp = TIMESTAMP(e.snapshot_date)
JOIN gift_gold.engagement_features g       ON g.customer_id = e.customer_id AND g.feature_timestamp = TIMESTAMP(e.snapshot_date)
JOIN gift_gold.support_features s          ON s.customer_id = e.customer_id AND s.feature_timestamp = TIMESTAMP(e.snapshot_date);

SELECT COUNT(*) AS training_rows, COUNT(DISTINCT customer_id) AS customers,
       COUNT(DISTINCT snapshot_date) AS weeks, ROUND(100 * AVG(lapsed), 1) AS percent_lapsed
FROM gift_ml.lapse_training;
