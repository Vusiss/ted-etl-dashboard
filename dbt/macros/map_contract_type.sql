{% macro map_contract_type(column) -%}
case trim({{ column }})
    when 'W' then 'Works'
    when 'U' then 'Supplies'
    when 'S' then 'Services'
    else 'Not specified'
end
{%- endmacro %}
