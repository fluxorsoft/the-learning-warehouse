{#- One row per line of a placed order: what was bought, in which category, at what price. -#}
{{ config(
    materialized="table",
    partition_by={"field": "event_time", "data_type": "timestamp", "granularity": "day"},
    cluster_by=["customer_id"]
) }}

select
    o.order_id,
    o.customer_id,
    o.event_time,
    line_number,
    json_value(line, "$.sku") as sku,
    json_value(line, "$.category") as category,
    cast(json_value(line, "$.quantity") as int64) as quantity,
    cast(json_value(line, "$.unit_price_gbp") as numeric) as unit_price_gbp
from {{ ref("orders") }} as o,
    unnest(json_query_array(o.lines)) as line with offset as line_number
where o.event_type = "placed"
