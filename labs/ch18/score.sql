-- Chapter 14: the weekly scoring job. Runs every Monday in the PROD project, after the gold features are built.
-- Rebuilds this week's customers from the feature tables, scores them with the promoted model, and adds the week's
-- list to gift_ml.weekly_at_risk. Two bands, because two actions: a phone call (cut-off 0.7) and an email (0.4).
CREATE TABLE IF NOT EXISTS gift_ml.weekly_at_risk (
  snapshot_date DATE, customer_id STRING, risk FLOAT64, action STRING, model_promoted STRING, scored_at TIMESTAMP)
PARTITION BY snapshot_date;

DELETE FROM gift_ml.weekly_at_risk
WHERE snapshot_date = (SELECT DATE(MAX(feature_timestamp)) FROM `pw-ebook.gift_gold.order_features`);

INSERT gift_ml.weekly_at_risk
WITH this_week AS (
  SELECT o.customer_id, DATE(o.feature_timestamp) AS snapshot_date,
    p.country, p.loyalty_tier, p.email_opt_in, p.tenure_days,
    o.orders_30d, o.orders_90d, o.orders_lifetime, o.spend_90d_gbp, o.avg_order_value_90d_gbp,
    o.days_since_last_order, o.return_rate_180d, o.distinct_categories_90d,
    g.sessions_7d, g.sessions_30d, g.active_days_30d, g.product_views_30d, g.add_to_cart_30d, g.searches_30d,
    g.days_since_last_visit,
    s.tickets_90d, s.complaints_90d, s.open_tickets, s.avg_resolution_hours_90d, s.days_since_last_ticket
  FROM `pw-ebook.gift_gold.order_features` o
  JOIN `pw-ebook.gift_gold.customer_profile_features` p USING (customer_id, feature_timestamp)
  JOIN `pw-ebook.gift_gold.engagement_features` g USING (customer_id, feature_timestamp)
  JOIN `pw-ebook.gift_gold.support_features` s USING (customer_id, feature_timestamp)
  WHERE o.feature_timestamp = (SELECT MAX(feature_timestamp) FROM `pw-ebook.gift_gold.order_features`)
    AND o.days_since_last_order <= 365
), scored AS (
  SELECT customer_id, snapshot_date, (SELECT prob FROM UNNEST(predicted_lapsed_probs) WHERE label = 1) AS risk
  FROM ML.PREDICT(MODEL gift_ml.lapse_risk, TABLE this_week)
)
SELECT snapshot_date, customer_id, risk,
       CASE WHEN risk >= 0.7 THEN 'call' ELSE 'email' END AS action,
       (SELECT CAST(MAX(promoted_at) AS STRING) FROM gift_ml.model_approvals) AS model_promoted,  -- which approval
       CURRENT_TIMESTAMP() AS scored_at
FROM scored WHERE risk >= 0.4;

SELECT snapshot_date, action, COUNT(*) AS customers, ROUND(AVG(risk), 3) AS average_risk
FROM gift_ml.weekly_at_risk
WHERE snapshot_date = (SELECT MAX(snapshot_date) FROM gift_ml.weekly_at_risk)
GROUP BY 1, 2 ORDER BY action;
