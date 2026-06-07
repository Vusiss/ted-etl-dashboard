{% macro map_buyer_type(column) -%}
case trim({{ column }})
    when '1'  then 'Ministry or national authority'
    when '2'  then 'National or federal agency'
    when '3'  then 'Regional or local authority'
    when '4'  then 'Utilities sector entity'
    when '5'  then 'EU institution or agency'
    when '5A' then 'Other international organisation'
    when '6'  then 'Body governed by public law'
    when '8'  then 'Other'
    when 'N'  then 'National or federal agency'
    when 'R'  then 'Regional or local agency'
    when 'Z'  then 'Not specified'
    else coalesce(nullif(trim({{ column }}), ''), 'Not specified')
end
{%- endmacro %}
