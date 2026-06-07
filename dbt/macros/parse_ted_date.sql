{% macro parse_ted_date(column) -%}
    case
        when nullif(trim({{ column }}), '') is not null
        then to_date(trim({{ column }}), 'DD/MM/YY')
    end
{%- endmacro %}
