{% macro multivalue_array(column, default) -%}
    string_to_array(
        regexp_replace(
            coalesce(nullif(trim({{ column }}), ''), '{{ default }}'),
            ';', '---', 'g'
        ),
        '---'
    )
{%- endmacro %}
