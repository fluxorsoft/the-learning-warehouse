-- Chapter 9: who to segment, and by what. Active customers (an order in the last year) as of the latest weekly
-- snapshot, described by how recently, how often and how much they buy, how much they browse, and how often they return.
CREATE OR REPLACE TABLE gift_ml.segment_input AS
SELECT o.customer_id,
       o.days_since_last_order, o.orders_90d, o.spend_90d_gbp, o.avg_order_value_90d_gbp,
       IFNULL(o.return_rate_180d, 0) AS return_rate_180d, g.sessions_30d, g.product_views_30d
FROM gift_gold.order_features o
JOIN gift_gold.engagement_features g USING (customer_id, feature_timestamp)
WHERE o.feature_timestamp = (SELECT MAX(feature_timestamp) FROM gift_gold.order_features)
  AND o.days_since_last_order <= 365;

SELECT COUNT(*) AS active_customers FROM gift_ml.segment_input;
