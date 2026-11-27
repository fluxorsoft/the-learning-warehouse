-- Chapter 16: the gate on the retrained candidate, against the model in PROD, on the same test weeks.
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
