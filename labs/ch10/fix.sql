-- Chapter 6: remove the broken record (bronze, and the copy silver took before its check failed).
DELETE FROM gift_bronze.kafka_orders WHERE key = 'O-BROKEN-1';
DELETE FROM gift_silver.orders WHERE order_id = 'O-BROKEN-1';
DELETE FROM gift_dbt_silver.orders WHERE order_id = 'O-BROKEN-1';
