-- Chapter 8: what leakage does to a model. Train the same model on the leaky table from Chapter 7, then mark it twice:
-- on its own leaky test weeks (where it looks brilliant) and on the honest test weeks (what production would see).
CREATE OR REPLACE TABLE gift_ml.lapse_split_leaky AS
SELECT l.*, s.split FROM gift_ml.lapse_training_leaky l JOIN gift_ml.lapse_split s USING (customer_id, snapshot_date);

CREATE OR REPLACE MODEL gift_ml.lapse_risk_leaky
OPTIONS (model_type = 'BOOSTED_TREE_CLASSIFIER', input_label_cols = ['lapsed'],
         data_split_method = 'CUSTOM', data_split_col = 'is_evaluation', max_iterations = 50, early_stop = TRUE) AS
SELECT * EXCEPT (customer_id, snapshot_date, split), split = 'evaluate' AS is_evaluation
FROM gift_ml.lapse_split_leaky WHERE split IN ('train', 'evaluate');

SELECT 'leaky test weeks' AS marked_on, ROUND(roc_auc, 3) AS roc_auc, ROUND(accuracy, 3) AS accuracy
FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_leaky,
  (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split_leaky WHERE split = 'test'))
UNION ALL
SELECT 'honest test weeks', ROUND(roc_auc, 3), ROUND(accuracy, 3)
FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_leaky,
  (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test'));
