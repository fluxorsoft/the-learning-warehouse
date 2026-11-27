-- Chapter 8: split by time. Learn from the past, check on later weeks, and keep the last weeks for a final test that
-- the model never sees while it is being built. A random split would let the model peek at weeks it is tested on.
CREATE OR REPLACE TABLE gift_ml.lapse_split AS
SELECT *,
  CASE WHEN snapshot_date <  '2026-04-06' THEN 'train'     -- January 2025 to March 2026
       WHEN snapshot_date <  '2026-06-01' THEN 'evaluate'  -- April and May 2026: used while training, to stop early
       ELSE 'test' END AS split                            -- June to August 2026: the final exam
FROM gift_ml.lapse_training;

SELECT split, COUNT(*) AS rows_, MIN(snapshot_date) AS first_week, MAX(snapshot_date) AS last_week,
       ROUND(100 * AVG(lapsed), 1) AS percent_lapsed
FROM gift_ml.lapse_split GROUP BY split ORDER BY first_week;
