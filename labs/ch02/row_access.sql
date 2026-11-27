-- Chapter 2: who can see which rows. Replace you@example.com with your own Google account.
-- The policy goes on a lab copy, not on gift_silver: a row access policy hides rows from everyone it does not name,
-- including the service account that runs Dataform.
CREATE SCHEMA IF NOT EXISTS gift_ml OPTIONS (location = 'europe-west2');

CREATE OR REPLACE TABLE gift_ml.customer_directory AS
SELECT customer_id, country, loyalty_tier, signup_date
FROM gift_silver.customers_history WHERE valid_to IS NULL AND NOT is_deleted;

SELECT 'before the policy' AS seen, COUNT(*) AS customers, COUNT(DISTINCT country) AS countries FROM gift_ml.customer_directory;

CREATE OR REPLACE ROW ACCESS POLICY uk_team ON gift_ml.customer_directory
GRANT TO ('user:you@example.com')
FILTER USING (country = 'United Kingdom');

SELECT 'with the policy' AS seen, COUNT(*) AS customers, COUNT(DISTINCT country) AS countries FROM gift_ml.customer_directory;

DROP ALL ROW ACCESS POLICIES ON gift_ml.customer_directory;
