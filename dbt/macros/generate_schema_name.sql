{#- Use each folder's dataset name as it is (gift_dbt_silver, gift_dbt_gold), not prefixed with the target's
    default dataset as dbt does out of the box. -#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {{ custom_schema_name if custom_schema_name else target.schema }}
{%- endmacro %}
