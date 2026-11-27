-- Chapter 7 (and 8): a training table that LEAKS, on purpose. order_features is joined to each customer's LATEST row,
-- not to the row for the snapshot date, so the features describe a later time than the label.
CREATE OR REPLACE TABLE gift_ml.lapse_training_leaky AS
SELECT t.* REPLACE (o.orders_30d AS orders_30d, o.orders_90d AS orders_90d, o.orders_lifetime AS orders_lifetime,
                    o.spend_90d_gbp AS spend_90d_gbp, o.avg_order_value_90d_gbp AS avg_order_value_90d_gbp,
                    o.days_since_last_order AS days_since_last_order, o.return_rate_180d AS return_rate_180d,
                    o.distinct_categories_90d AS distinct_categories_90d)
FROM gift_ml.lapse_training t
JOIN (SELECT * FROM gift_gold.order_features
      QUALIFY ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY feature_timestamp DESC) = 1) o
  USING (customer_id);
