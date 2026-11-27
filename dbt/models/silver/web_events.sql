{#- One row per web event, parsed from the Pub/Sub messages. A redelivered message keeps its message ID and is kept
    once. -#}
{{ config(
    materialized="incremental",
    incremental_strategy="merge",
    unique_key="message_id",
    partition_by={"field": "event_time", "data_type": "timestamp", "granularity": "day"},
    cluster_by=["customer_id"]
) }}

select
    message_id,
    json_value(data, "$.customer_id") as customer_id,
    json_value(data, "$.session_id") as session_id,
    json_value(data, "$.event_type") as event_type,
    json_value(data, "$.product_category") as product_category,
    timestamp(json_value(data, "$.event_time")) as event_time,
    publish_time
from {{ source("bronze", "events_web") }}
{% if is_incremental() %}
where publish_time > (select timestamp_sub(max(publish_time), interval {{ var("late_arrival_days") }} day) from {{ this }})
{% endif %}
qualify row_number() over (partition by message_id order by publish_time) = 1
