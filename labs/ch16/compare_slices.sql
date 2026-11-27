-- Chapter 16: champion and candidate, slice by slice: what the reviewer needs to decide.
SELECT 'all' AS slice,
  (SELECT ROUND(roc_auc, 3) FROM ML.EVALUATE(MODEL `pw-ebook-prod.gift_ml.lapse_risk`,
     (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND TRUE))) AS champion,
  (SELECT ROUND(roc_auc, 3) FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_candidate,
     (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND TRUE))) AS candidate
UNION ALL
SELECT 'tier: bronze' AS slice,
  (SELECT ROUND(roc_auc, 3) FROM ML.EVALUATE(MODEL `pw-ebook-prod.gift_ml.lapse_risk`,
     (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'bronze'))) AS champion,
  (SELECT ROUND(roc_auc, 3) FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_candidate,
     (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'bronze'))) AS candidate
UNION ALL
SELECT 'tier: silver' AS slice,
  (SELECT ROUND(roc_auc, 3) FROM ML.EVALUATE(MODEL `pw-ebook-prod.gift_ml.lapse_risk`,
     (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'silver'))) AS champion,
  (SELECT ROUND(roc_auc, 3) FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_candidate,
     (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'silver'))) AS candidate
UNION ALL
SELECT 'tier: gold' AS slice,
  (SELECT ROUND(roc_auc, 3) FROM ML.EVALUATE(MODEL `pw-ebook-prod.gift_ml.lapse_risk`,
     (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'gold'))) AS champion,
  (SELECT ROUND(roc_auc, 3) FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_candidate,
     (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test' AND loyalty_tier = 'gold'))) AS candidate;
