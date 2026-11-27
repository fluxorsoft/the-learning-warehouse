-- Chapter 12 (and 14): the customers to score this week. Active customers as of the latest weekly snapshot, with the
-- same features the model learned from. No label: their future has not happened yet.
CREATE OR REPLACE TABLE gift_ml.customers_this_week AS
SELECT
  o.customer_id, o.feature_timestamp AS snapshot_date,
  p.country, p.loyalty_tier, p.email_opt_in, p.tenure_days,
  o.orders_30d, o.orders_90d, o.orders_lifetime, o.spend_90d_gbp, o.avg_order_value_90d_gbp,
  o.days_since_last_order, o.return_rate_180d, o.distinct_categories_90d,
  g.sessions_7d, g.sessions_30d, g.active_days_30d, g.product_views_30d, g.add_to_cart_30d, g.searches_30d,
  g.days_since_last_visit,
  s.tickets_90d, s.complaints_90d, s.open_tickets, s.avg_resolution_hours_90d, s.days_since_last_ticket
FROM gift_gold.order_features o
JOIN gift_gold.customer_profile_features p USING (customer_id, feature_timestamp)
JOIN gift_gold.engagement_features g USING (customer_id, feature_timestamp)
JOIN gift_gold.support_features s USING (customer_id, feature_timestamp)
WHERE o.feature_timestamp = (SELECT MAX(feature_timestamp) FROM gift_gold.order_features)
  AND o.days_since_last_order <= 365;

SELECT COUNT(*) AS customers_to_score, MIN(snapshot_date) AS as_of FROM gift_ml.customers_this_week;
