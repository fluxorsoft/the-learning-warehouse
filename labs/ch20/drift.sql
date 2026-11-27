-- Chapter 15: has this week's data drifted from what the model learned on? Compares each feature's distribution in
-- the training weeks with this week's customers. A numeric feature is flagged when its Jensen-Shannon divergence is
-- above the threshold; a category when its L-infinity distance is.
SELECT input AS feature, metric, ROUND(value, 3) AS drift, threshold, is_anomaly
FROM ML.VALIDATE_DATA_DRIFT(
  (SELECT * EXCEPT (customer_id, snapshot_date, split, lapsed) FROM `pw-ebook.gift_ml.lapse_split` WHERE split = 'train'),
  (SELECT * EXCEPT (customer_id, snapshot_date) FROM `pw-ebook.gift_ml.customers_this_week`),
  STRUCT(0.1 AS categorical_default_threshold, 0.1 AS numerical_default_threshold))
ORDER BY value DESC;
