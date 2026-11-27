-- Chapter 8: the final exam, on weeks the model has never seen.
SELECT 'lapse_risk_v1' AS model, ROUND(roc_auc, 3) AS roc_auc, ROUND(precision, 3) AS precision_,
       ROUND(recall, 3) AS recall, ROUND(accuracy, 3) AS accuracy, ROUND(f1_score, 3) AS f1, ROUND(log_loss, 3) AS log_loss
FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_v1,
                 (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test'));

-- The confusion matrix at the default threshold of 0.5
SELECT * FROM ML.CONFUSION_MATRIX(MODEL gift_ml.lapse_risk_v1,
                 (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test'));
