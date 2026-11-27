{#- The entity table the models train from: who, as of when, and the label. One row per active
    customer (an order in the year before) per weekly snapshot whose label window has closed. lapsed = 1 when the
    customer placed no order in the 90 days from the snapshot. The label looks forward from snapshot_date; the
    feature tables only look back, so nothing leaks. -#}
{{ config(
    materialized="incremental",
    incremental_strategy="merge",
    unique_key=["customer_id", "snapshot_date"],
    partition_by={"field": "snapshot_date", "data_type": "date", "granularity": "day"},
    cluster_by=["customer_id"]
) }}

with snapshots as (
    select feature_timestamp
    from {{ ref("feature_dates") }}
    where feature_timestamp <= timestamp_sub((select max(event_time) from {{ ref("orders") }}), interval {{ var("label_days") }} day)
    {% if is_incremental() %}
      and date(feature_timestamp) > (select max(snapshot_date) from {{ this }})
    {% endif %}
)
select
    p.customer_id,
    date(p.feature_timestamp) as snapshot_date,
    if(countif(o.event_time >= p.feature_timestamp
               and o.event_time < timestamp_add(p.feature_timestamp, interval {{ var("label_days") }} day)) = 0, 1, 0) as lapsed
from {{ ref("customer_profile_features") }} as p
join snapshots as s using (feature_timestamp)
join {{ ref("orders") }} as o
  on o.customer_id = p.customer_id
 and o.event_type = "placed"
 and o.event_time >= timestamp_sub(p.feature_timestamp, interval {{ var("active_days") }} day)
 and o.event_time < timestamp_add(p.feature_timestamp, interval {{ var("label_days") }} day)
group by p.customer_id, p.feature_timestamp
having countif(o.event_time < p.feature_timestamp) > 0
