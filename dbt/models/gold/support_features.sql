{#- Feature table: the customer's support contacts before each snapshot. A ticket counts as open at the snapshot if it
    was opened before it and not resolved by then; a resolution time only counts once it happened. -#}
{{ config(
    materialized="incremental",
    incremental_strategy="merge",
    unique_key=["customer_id", "feature_timestamp"],
    partition_by={"field": "feature_timestamp", "data_type": "timestamp", "granularity": "day"},
    cluster_by=["customer_id"]
) }}

{%- set complaints = var("complaints") | map("tojson") | join(", ") %}

with customers as (
    select customer_id, feature_timestamp from {{ ref("customer_profile_features") }}
    {% if is_incremental() %}
    where feature_timestamp > (select max(feature_timestamp) from {{ this }})
    {% endif %}
)
select
    c.customer_id,
    c.feature_timestamp,
    countif(t.opened_at >= timestamp_sub(c.feature_timestamp, interval 90 day)) as tickets_90d,
    countif(t.opened_at >= timestamp_sub(c.feature_timestamp, interval 90 day)
            and t.ticket_type in ({{ complaints }})) as complaints_90d,
    countif(t.ticket_id is not null and (t.resolved_at is null or t.resolved_at >= c.feature_timestamp)) as open_tickets,
    round(avg(if(t.resolved_at < c.feature_timestamp
                 and t.resolved_at >= timestamp_sub(c.feature_timestamp, interval 90 day),
                 timestamp_diff(t.resolved_at, t.opened_at, minute) / 60, null)), 1) as avg_resolution_hours_90d,
    date_diff(date(c.feature_timestamp), date(max(t.opened_at)), day) as days_since_last_ticket
from customers as c
left join {{ ref("support_tickets") }} as t
  on t.customer_id = c.customer_id and t.opened_at < c.feature_timestamp
group by c.customer_id, c.feature_timestamp
