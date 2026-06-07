{% macro map_procedure_type(column) -%}
case trim({{ column }})
    when 'OPE' then 'Open Procedure'
    when 'RES' then 'Restricted Procedure'
    when 'NEG' then 'Negotiated with Prior Publication'
    when 'NEC' then 'Negotiated with Prior Publication'
    when 'COD' then 'Competitive Dialogue'
    when 'AWP' then 'Award Without Prior Publication'
    when 'NOP' then 'Negotiated Without Prior Publication'
    when 'NOC' then 'Negotiated Without Prior Publication'
    when 'NIC' then 'Negotiated with Prior Publication (Innovation)'
    when 'NIP' then 'Negotiated with Prior Publication (Innovation)'
    when 'INP' then 'Innovation Partnership'
    else coalesce(nullif(trim({{ column }}), ''), 'Not specified')
end
{%- endmacro %}
