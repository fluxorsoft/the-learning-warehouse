{#- Feature table: who the customer was at each weekly snapshot, from the silver history (the state valid then, never
    today's). Each run adds the snapshots it does not have yet; the first run back-fills them all. -#}
{{ config(
    materialized="incremental",
    incremental_strategy="merge",
    unique_key=["customer_id", "feature_timestamp"],
    partition_by={"field": "feature_timestamp", "data_type": "timestamp", "granularity": "day"},
    cluster_by=["customer_id"]
) }}

with snapshots as (
    select feature_timestamp from {{ ref("feature_dates") }}
    {% if is_incremental() %}
    where feature_timestamp > (select max(feature_timestamp) from {{ this }})
    {% endif %}
)
select
    h.customer_id,
    s.feature_timestamp,
    h.country,
    h.loyalty_tier,
    h.email_opt_in,
    date_diff(date(s.feature_timestamp), h.signup_date, day) as tenure_days
from snapshots as s
join {{ ref("customers_history") }} as h
  on h.valid_from < s.feature_timestamp
 and (h.valid_to is null or h.valid_to >= s.feature_timestamp)
where not h.is_deleted
