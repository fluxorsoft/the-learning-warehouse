{#- Silver job 1: every change to a customer once. Datastream delivers at least once, so a change can land twice;
    it is kept once by its change ID (the merge key). Each run re-reads the last few days of arrivals, so late rows
    land. -#}
{{ config(
    materialized="incremental",
    incremental_strategy="merge",
    unique_key="change_id",
    partition_by={"field": "changed_at", "data_type": "timestamp", "granularity": "day"},
    cluster_by=["customer_id"]
) }}

select
    datastream_metadata.uuid as change_id,
    customer_id,
    country,
    loyalty_tier,
    email_opt_in,
    signup_date,
    timestamp_millis(datastream_metadata.source_timestamp) as changed_at,
    datastream_metadata.change_type as change_type,
    datastream_metadata.is_deleted as is_deleted,
    ingested_at
from {{ source("bronze", "cdc_customers") }}
{% if is_incremental() %}
where ingested_at > (select timestamp_sub(max(ingested_at), interval {{ var("late_arrival_days") }} day) from {{ this }})
{% endif %}
qualify row_number() over (partition by datastream_metadata.uuid order by ingested_at) = 1
