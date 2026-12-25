{#- Modelin şeması dbt_project.yml'deki adıyla kullanılır: silver ya da gold. -#}
{% macro generate_schema_name(custom_schema_name, node) -%}
  {{ custom_schema_name if custom_schema_name is not none else target.schema }}
{%- endmacro %}
