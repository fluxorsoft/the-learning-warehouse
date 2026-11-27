-- Chapter 9: try 3, 4, 5 and 6 segments. A lower Davies-Bouldin index means groups that are tighter and further apart.
CREATE OR REPLACE MODEL gift_ml.segments_k3 OPTIONS (model_type = 'KMEANS', num_clusters = 3, standardize_features = TRUE)
AS SELECT * EXCEPT (customer_id) FROM gift_ml.segment_input;
CREATE OR REPLACE MODEL gift_ml.segments_k4 OPTIONS (model_type = 'KMEANS', num_clusters = 4, standardize_features = TRUE)
AS SELECT * EXCEPT (customer_id) FROM gift_ml.segment_input;
CREATE OR REPLACE MODEL gift_ml.segments_k5 OPTIONS (model_type = 'KMEANS', num_clusters = 5, standardize_features = TRUE)
AS SELECT * EXCEPT (customer_id) FROM gift_ml.segment_input;
CREATE OR REPLACE MODEL gift_ml.segments_k6 OPTIONS (model_type = 'KMEANS', num_clusters = 6, standardize_features = TRUE)
AS SELECT * EXCEPT (customer_id) FROM gift_ml.segment_input;

SELECT 3 AS k, ROUND(davies_bouldin_index, 3) AS davies_bouldin, ROUND(mean_squared_distance, 3) AS mean_sq_distance FROM ML.EVALUATE(MODEL gift_ml.segments_k3)
UNION ALL SELECT 4, ROUND(davies_bouldin_index, 3), ROUND(mean_squared_distance, 3) FROM ML.EVALUATE(MODEL gift_ml.segments_k4)
UNION ALL SELECT 5, ROUND(davies_bouldin_index, 3), ROUND(mean_squared_distance, 3) FROM ML.EVALUATE(MODEL gift_ml.segments_k5)
UNION ALL SELECT 6, ROUND(davies_bouldin_index, 3), ROUND(mean_squared_distance, 3) FROM ML.EVALUATE(MODEL gift_ml.segments_k6)
ORDER BY k;
