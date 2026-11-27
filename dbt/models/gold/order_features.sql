{#- Feature table: buying behaviour before each weekly snapshot. Only orders before feature_timestamp count, so a
    training row never sees the future. One row per customer in customer_profile_features per snapshot. -#}
{{ config(
    materialized="incremental",
    incremental_strategy="merge",
    unique_key=["customer_id", "feature_timestamp"],
    partition_by={"field": "feature_timestamp", "data_type": "timestamp", "granularity": "day"},
    cluster_by=["customer_id"]
) }}

with customers as (
    select customer_id, feature_timestamp from {{ ref("customer_profile_features") }}
    {% if is_incremental() %}
    where feature_timestamp > (select max(feature_timestamp) from {{ this }})
    {% endif %}
),
orders as (
    select
        c.customer_id,
        c.feature_timestamp,
        countif(o.event_type = "placed" and o.event_time >= timestamp_sub(c.feature_timestamp, interval 30 day)) as orders_30d,
        countif(o.event_type = "placed" and o.event_time >= timestamp_sub(c.feature_timestamp, interval 90 day)) as orders_90d,
        countif(o.event_type = "placed") as orders_lifetime,
        sum(if(o.event_type = "placed" and o.event_time >= timestamp_sub(c.feature_timestamp, interval 90 day), o.total_gbp, 0)) as spend_90d_gbp,
        max(if(o.event_type = "placed", o.event_time, null)) as last_order_at,
        countif(o.event_type = "placed" and o.event_time >= timestamp_sub(c.feature_timestamp, interval 180 day)) as orders_180d,
        countif(o.event_type = "returned" and o.event_time >= timestamp_sub(c.feature_timestamp, interval 180 day)) as returns_180d
    from customers as c
    left join {{ ref("orders") }} as o
      on o.customer_id = c.customer_id and o.event_time < c.feature_timestamp
    group by c.customer_id, c.feature_timestamp
),
categories as (
    select c.customer_id, c.feature_timestamp, count(distinct l.category) as distinct_categories_90d
    from customers as c
    join {{ ref("order_lines") }} as l
      on l.customer_id = c.customer_id
     and l.event_time < c.feature_timestamp
     and l.event_time >= timestamp_sub(c.feature_timestamp, interval 90 day)
    group by c.customer_id, c.feature_timestamp
)
select
    o.customer_id,
    o.feature_timestamp,
    o.orders_30d,
    o.orders_90d,
    o.orders_lifetime,
    round(o.spend_90d_gbp, 2) as spend_90d_gbp,
    round(safe_divide(o.spend_90d_gbp, nullif(o.orders_90d, 0)), 2) as avg_order_value_90d_gbp,
    date_diff(date(o.feature_timestamp), date(o.last_order_at), day) as days_since_last_order,
    round(safe_divide(o.returns_180d, nullif(o.orders_180d, 0)), 3) as return_rate_180d,
    coalesce(c.distinct_categories_90d, 0) as distinct_categories_90d
from orders as o
left join categories as c using (customer_id, feature_timestamp)
