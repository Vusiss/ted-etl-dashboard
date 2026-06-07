{% macro split_first(column, delimiter='---') -%}
    trim(split_part(coalesce({{ column }}, ''), '{{ delimiter }}', 1))
{%- endmacro %}
