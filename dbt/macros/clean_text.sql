{% macro clean_text(column, default=none) -%}
    {%- if default is none -%}
        nullif(trim({{ column }}), '')
    {%- else -%}
        coalesce(nullif(trim({{ column }}), ''), '{{ default }}')
    {%- endif -%}
{%- endmacro %}
