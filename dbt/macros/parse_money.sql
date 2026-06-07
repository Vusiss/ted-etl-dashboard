{% macro parse_money(column) -%}
    case
        when nullif(trim({{ column }}), '') is not null
         and trim({{ column }})::numeric > 0
        then trim({{ column }})::numeric(20, 4)
    end
{%- endmacro %}
