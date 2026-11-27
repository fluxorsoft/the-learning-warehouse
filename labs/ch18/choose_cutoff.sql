-- Chapter 14: choosing the cut-off with the business. For each threshold: how many real lapsers it catches (recall),
-- how many flagged customers really lapse (precision), on the test weeks; and how many customers it would flag this week.
WITH curve AS (
  SELECT threshold, recall, false_positive_rate, true_positives, false_positives
  FROM ML.ROC_CURVE(MODEL `${project}.gift_ml.lapse_risk`,
         (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM `pw-ebook.gift_ml.lapse_split` WHERE split = 'test'),
         GENERATE_ARRAY(0.3, 0.8, 0.1))
)
SELECT ROUND(threshold, 1) AS cut_off, ROUND(recall, 3) AS recall,
       ROUND(SAFE_DIVIDE(true_positives, true_positives + false_positives), 3) AS precision_,
       (SELECT COUNT(*) FROM ML.PREDICT(MODEL `${project}.gift_ml.lapse_risk`,
          (SELECT * EXCEPT (snapshot_date) FROM `pw-ebook.gift_ml.customers_this_week`)), UNNEST(predicted_lapsed_probs) q
        WHERE q.label = 1 AND q.prob >= curve.threshold) AS flagged_this_week
FROM curve ORDER BY cut_off;
