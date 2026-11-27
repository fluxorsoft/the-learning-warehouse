{#- One row per order event (placed or returned), parsed from the Kafka records. A record the sink wrote twice has
    the same topic, partition and offset and is kept once. -#}
{{ config(
    materialized="incremental",
    incremental_strategy="merge",
    unique_key=["order_id", "event_type"],
    partition_by={"field": "event_time", "data_type": "timestamp", "granularity": "day"},
    cluster_by=["customer_id"]
) }}

select
    json_value(value, "$.order_id") as order_id,
    json_value(value, "$.customer_id") as customer_id,
    json_value(value, "$.event_type") as event_type,
    timestamp(json_value(value, "$.event_time")) as event_time,
    cast(json_value(value, "$.total_gbp") as numeric) as total_gbp,
    json_query(value, "$.lines") as lines,
    kafka_timestamp,
    topic,
    `partition` as kafka_partition,
    `offset` as kafka_offset
from {{ source("bronze", "kafka_orders") }}
{% if is_incremental() %}
where kafka_timestamp > (select timestamp_sub(max(kafka_timestamp), interval {{ var("late_arrival_days") }} day) from {{ this }})
{% endif %}
qualify row_number() over (partition by topic, `partition`, `offset` order by kafka_timestamp) = 1
