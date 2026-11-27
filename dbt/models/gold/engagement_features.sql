{#- Feature table: how the customer used the website in the weeks before each snapshot. Only events before
    feature_timestamp count, looking back at most 90 days. -#}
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
)
select
    c.customer_id,
    c.feature_timestamp,
    count(distinct if(e.event_time >= timestamp_sub(c.feature_timestamp, interval 7 day), e.session_id, null)) as sessions_7d,
    count(distinct if(e.event_time >= timestamp_sub(c.feature_timestamp, interval 30 day), e.session_id, null)) as sessions_30d,
    count(distinct if(e.event_time >= timestamp_sub(c.feature_timestamp, interval 30 day), date(e.event_time), null)) as active_days_30d,
    countif(e.event_type = "product_view" and e.event_time >= timestamp_sub(c.feature_timestamp, interval 30 day)) as product_views_30d,
    countif(e.event_type = "add_to_cart" and e.event_time >= timestamp_sub(c.feature_timestamp, interval 30 day)) as add_to_cart_30d,
    countif(e.event_type = "search" and e.event_time >= timestamp_sub(c.feature_timestamp, interval 30 day)) as searches_30d,
    date_diff(date(c.feature_timestamp), date(max(e.event_time)), day) as days_since_last_visit
from customers as c
left join {{ ref("web_events") }} as e
  on e.customer_id = c.customer_id
 and e.event_time < c.feature_timestamp
 and e.event_time >= timestamp_sub(c.feature_timestamp, interval 90 day)
group by c.customer_id, c.feature_timestamp
