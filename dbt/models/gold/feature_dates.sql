{#- The weekly snapshot times: every Monday 00:00 UTC from the first snapshot to the last full week with orders. -#}
{{ config(materialized="view") }}

select timestamp(d) as feature_timestamp
from unnest(generate_date_array(
    date "{{ var('first_snapshot') }}",
    (select date_trunc(date(max(event_time)), week(monday)) from {{ ref("orders") }}),
    interval 1 week)) as d
