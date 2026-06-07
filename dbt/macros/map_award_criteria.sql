{% macro map_award_criteria(column) -%}
case trim({{ column }})
    when 'M' then 'Lowest price'
    when 'V' then 'Best price-quality ratio'
    when 'L' then 'Other criteria'
    else 'Not specified'
end
{%- endmacro %}
