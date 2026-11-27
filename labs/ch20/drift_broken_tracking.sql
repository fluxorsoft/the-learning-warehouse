-- Chapter 15: the same check after the website's tracking breaks. A release on Friday stops sending page views:
-- every web feature reads zero for this week's customers. Nothing fails; the numbers are just wrong.
SELECT input AS feature, metric, ROUND(value, 3) AS drift, threshold, is_anomaly
FROM ML.VALIDATE_DATA_DRIFT(
  (SELECT * EXCEPT (customer_id, snapshot_date, split, lapsed) FROM `pw-ebook.gift_ml.lapse_split` WHERE split = 'train'),
  (SELECT * EXCEPT (customer_id, snapshot_date) REPLACE (0 AS sessions_7d, 0 AS sessions_30d, 0 AS active_days_30d,
          0 AS product_views_30d, 0 AS add_to_cart_30d, 0 AS searches_30d)
   FROM `pw-ebook.gift_ml.customers_this_week`),
  STRUCT(0.1 AS categorical_default_threshold, 0.1 AS numerical_default_threshold))
WHERE is_anomaly
ORDER BY value DESC;

-- What the model does with the broken data: how many customers it would flag
SELECT 'tracking working' AS week, COUNTIF((SELECT prob FROM UNNEST(predicted_lapsed_probs) WHERE label = 1) >= 0.7) AS to_call
FROM ML.PREDICT(MODEL `pw-ebook.gift_ml.lapse_risk_v1`, (SELECT * EXCEPT (snapshot_date) FROM `pw-ebook.gift_ml.customers_this_week`))
UNION ALL
SELECT 'tracking broken', COUNTIF((SELECT prob FROM UNNEST(predicted_lapsed_probs) WHERE label = 1) >= 0.7)
FROM ML.PREDICT(MODEL `pw-ebook.gift_ml.lapse_risk_v1`,
  (SELECT * EXCEPT (snapshot_date) REPLACE (0 AS sessions_7d, 0 AS sessions_30d, 0 AS active_days_30d,
          0 AS product_views_30d, 0 AS add_to_cart_30d, 0 AS searches_30d) FROM `pw-ebook.gift_ml.customers_this_week`));
