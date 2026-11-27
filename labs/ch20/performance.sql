-- Chapter 15: performance once the truth arrives. Labels come 90 days late, so each week's predictions can be marked
-- three months after they were made. Week by week on the test weeks: how many lapsers the model caught, and how many
-- of its flags were right, at the cut-off of 0.5.
SELECT snapshot_date,
       COUNT(*) AS customers,
       ROUND(AVG(lapsed), 3) AS lapse_rate,
       ROUND(SAFE_DIVIDE(COUNTIF(predicted_lapsed = 1 AND lapsed = 1), COUNTIF(lapsed = 1)), 3) AS recall,
       ROUND(SAFE_DIVIDE(COUNTIF(predicted_lapsed = 1 AND lapsed = 1), COUNTIF(predicted_lapsed = 1)), 3) AS precision_
FROM ML.PREDICT(MODEL `pw-ebook.gift_ml.lapse_risk_v1`,
  (SELECT * EXCEPT (split) FROM `pw-ebook.gift_ml.lapse_split` WHERE split = 'test'))
GROUP BY snapshot_date ORDER BY snapshot_date;
