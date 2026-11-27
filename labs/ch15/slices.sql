-- Chapter 11: one number hides groups the model fails. The same test weeks, slice by slice.
SELECT 'all' AS slice, ROUND(roc_auc, 3) AS roc_auc, ROUND(recall, 3) AS recall,
  (SELECT COUNT(*) FROM gift_ml.lapse_split WHERE split = 'test' AND TRUE) AS rows_
FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_v1,
  (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND TRUE))
UNION ALL
SELECT 'tier: bronze' AS slice, ROUND(roc_auc, 3) AS roc_auc, ROUND(recall, 3) AS recall,
  (SELECT COUNT(*) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'bronze') AS rows_
FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_v1,
  (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'bronze'))
UNION ALL
SELECT 'tier: silver' AS slice, ROUND(roc_auc, 3) AS roc_auc, ROUND(recall, 3) AS recall,
  (SELECT COUNT(*) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'silver') AS rows_
FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_v1,
  (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'silver'))
UNION ALL
SELECT 'tier: gold' AS slice, ROUND(roc_auc, 3) AS roc_auc, ROUND(recall, 3) AS recall,
  (SELECT COUNT(*) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'gold') AS rows_
FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_v1,
  (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'gold'))
UNION ALL
SELECT 'country: United Kingdom' AS slice, ROUND(roc_auc, 3) AS roc_auc, ROUND(recall, 3) AS recall,
  (SELECT COUNT(*) FROM gift_ml.lapse_split WHERE split = 'test' AND country = 'United Kingdom') AS rows_
FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_v1,
  (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND country = 'United Kingdom'))
UNION ALL
SELECT 'country: elsewhere' AS slice, ROUND(roc_auc, 3) AS roc_auc, ROUND(recall, 3) AS recall,
  (SELECT COUNT(*) FROM gift_ml.lapse_split WHERE split = 'test' AND country != 'United Kingdom') AS rows_
FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_v1,
  (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND country != 'United Kingdom'));
