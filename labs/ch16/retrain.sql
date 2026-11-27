-- Chapter 16: the retraining job. Runs in the TEST project, on a schedule (monthly) or when drift says so.
-- It trains a candidate on the most recent twelve months only, marks it with the same gate as Chapter 11 against the
-- model in PROD, and stops if it is not good enough. It never promotes: a person does that (Chapter 13 and 17).
CREATE OR REPLACE MODEL gift_ml.lapse_risk_candidate
OPTIONS (model_type = 'BOOSTED_TREE_CLASSIFIER', input_label_cols = ['lapsed'],
         data_split_method = 'CUSTOM', data_split_col = 'is_evaluation', max_iterations = 50, early_stop = TRUE,
         enable_global_explain = TRUE) AS
SELECT * EXCEPT (customer_id, snapshot_date, split), split = 'evaluate' AS is_evaluation
FROM gift_ml.lapse_split
WHERE split IN ('train', 'evaluate') AND snapshot_date >= '2025-04-07';   -- the last 12 months before the evaluation weeks

BEGIN
  DECLARE champion_auc FLOAT64 DEFAULT (
    SELECT roc_auc FROM ML.EVALUATE(MODEL `pw-ebook-prod.gift_ml.lapse_risk`,
      (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test')));
  DECLARE candidate_auc FLOAT64 DEFAULT (
    SELECT roc_auc FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_candidate,
      (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test')));
  SELECT ROUND(champion_auc, 4) AS champion_roc_auc, ROUND(candidate_auc, 4) AS candidate_roc_auc;
  ASSERT candidate_auc >= 0.70 AS 'Retrain: the candidate is below the minimum. Nothing to review.';
  ASSERT candidate_auc >= champion_auc - 0.005 AS 'Retrain: the candidate is worse than the champion. Nothing to review.';
END;
