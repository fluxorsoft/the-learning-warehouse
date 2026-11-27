-- Chapter 11: the evaluation gate. A challenger may replace the champion only if, on the same test weeks, it is at
-- least as good (ROC AUC no more than 0.005 lower) and clears an absolute floor. ASSERT fails the whole script
-- otherwise: in a schedule or a CI job, that failure is what stops the release.
DECLARE champion_auc FLOAT64 DEFAULT (
  SELECT roc_auc FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_v1,
    (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test')));
DECLARE challenger_auc FLOAT64 DEFAULT (
  SELECT roc_auc FROM ML.EVALUATE(MODEL gift_ml.lapse_risk_weak,
    (SELECT * EXCEPT (customer_id, snapshot_date, split) FROM gift_ml.lapse_split WHERE split = 'test')));

SELECT ROUND(champion_auc, 3) AS champion_roc_auc, ROUND(challenger_auc, 3) AS challenger_roc_auc;

ASSERT challenger_auc >= 0.70
  AS 'Gate: the challenger is below the minimum ROC AUC of 0.70. It does not ship.';
ASSERT challenger_auc >= champion_auc - 0.005
  AS 'Gate: the challenger is worse than the champion on the test weeks. It does not ship.';
