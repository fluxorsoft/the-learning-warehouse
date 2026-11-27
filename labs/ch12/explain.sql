-- Chapter 12: what the model learned overall: which features matter most across all predictions.
SELECT feature, ROUND(attribution, 4) AS importance
FROM ML.GLOBAL_EXPLAIN(MODEL gift_ml.lapse_risk_v1)
ORDER BY attribution DESC LIMIT 10;

-- And why, for the ten customers most at risk this week: the three features that pushed each prediction most.
-- For a classifier, probability is the model's confidence in the class it predicts, and the reasons explain that
-- prediction; so we take the customers predicted to lapse (predicted_lapsed = 1), most confident first.
SELECT customer_id, ROUND(probability, 3) AS risk,
       ARRAY_TO_STRING(ARRAY(
         SELECT FORMAT('%s %+.2f', feature, attribution) FROM UNNEST(top_feature_attributions)
         ORDER BY ABS(attribution) DESC), ' | ') AS top_reasons
FROM ML.EXPLAIN_PREDICT(MODEL gift_ml.lapse_risk_v1,
       (SELECT * EXCEPT (snapshot_date) FROM gift_ml.customers_this_week),
       STRUCT(3 AS top_k_features))
WHERE predicted_lapsed = 1
ORDER BY probability DESC LIMIT 10;
