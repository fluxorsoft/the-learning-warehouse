-- Chapter 11: a challenger that is worse on purpose. It only knows who the customer is (country, loyalty tier,
-- tenure), not how they behave: the kind of model a hurried change can produce.
CREATE OR REPLACE MODEL gift_ml.lapse_risk_weak
OPTIONS (model_type = 'BOOSTED_TREE_CLASSIFIER', input_label_cols = ['lapsed'],
         data_split_method = 'CUSTOM', data_split_col = 'is_evaluation', max_iterations = 50, early_stop = TRUE) AS
SELECT lapsed, country, loyalty_tier, email_opt_in, tenure_days, split = 'evaluate' AS is_evaluation
FROM gift_ml.lapse_split WHERE split IN ('train', 'evaluate');
