{% macro yes_no(column) -%}
    case trim({{ column }})
        when 'Y' then 'Yes'
        when 'N' then 'No'
        else 'Unknown'
    end
{%- endmacro %}
