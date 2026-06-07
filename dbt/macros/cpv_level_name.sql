{% macro cpv_level_name(prefix_len) -%}
    {%- set zeros = 8 - prefix_len -%}
    select distinct on (left(cpv_code_str, {{ prefix_len }}))
        left(cpv_code_str, {{ prefix_len }}) as level_code,
        cpv_name                             as level_name
    from cpv_base
    where right(cpv_code_str, {{ zeros }}) = repeat('0', {{ zeros }})
    order by left(cpv_code_str, {{ prefix_len }}), cpv_code
{%- endmacro %}
