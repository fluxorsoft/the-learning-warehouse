-- Chapter 8: the lapse-risk model, boosted trees. customer_id and snapshot_date say WHO and WHEN, not anything about
-- behaviour, so they are left out of the features.
CREATE OR REPLACE MODEL gift_ml.lapse_risk_v1
OPTIONS (
  model_type = 'BOOSTED_TREE_CLASSIFIER',
  input_label_cols = ['lapsed'],
  data_split_method = 'CUSTOM',          -- we decide which rows check the training, by time
  data_split_col = 'is_evaluation',
  max_iterations = 50,
  early_stop = TRUE,                     -- stop adding trees when the evaluation rows stop improving
  enable_global_explain = TRUE           -- keep what is needed to explain the model (Chapter 12)
) AS
SELECT * EXCEPT (customer_id, snapshot_date, split), split = 'evaluate' AS is_evaluation
FROM gift_ml.lapse_split
WHERE split IN ('train', 'evaluate');
