-- Chapter 6: break the data on purpose. An order arrives with no customer: the kind of record a bug upstream sends.
INSERT INTO gift_bronze.kafka_orders (topic, `partition`, `offset`, kafka_timestamp, key, value)
VALUES ('retail.orders', 0, 999999999, CURRENT_TIMESTAMP(), 'O-BROKEN-1',
        '{"order_id": "O-BROKEN-1", "event_type": "placed", "event_time": "2026-11-14T12:00:00+00:00", "total_gbp": 42.0, "lines": []}');
