{% macro map_cae_type(column_name) %}
case trim({{ column_name }})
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
    else coalesce(nullif(trim({{ column_name }}), ''), 'Not specified')
end
{% endmacro %}

{% macro map_main_activity(column_name) %}
case upper(trim({{ column_name }}))
    when 'HEALTH'                        then 'Healthcare'
    when 'EDUCATION'                     then 'Education'
    when 'DEFENCE'                       then 'Defence'
    when 'HOUSING'                       then 'Housing & Community'
    when 'ENVIRONMENT'                   then 'Environment'
    when 'GENERAL_PUBLIC_SERVICES'       then 'General Public Services'
    when 'ECONOMIC_AND_FINANCIAL_AFFAIRS' then 'Economic & Financial Affairs'
    when 'PUBLIC_ORDER_AND_SAFETY'       then 'Public Order & Safety'
    when 'SOCIAL_PROTECTION'             then 'Social Protection'
    when 'RECREATION_CULTURE_AND_RELIGION' then 'Recreation, Culture & Religion'
    when 'OTHER'                         then 'Other'
    else coalesce(nullif(trim({{ column_name }}), ''), 'Other')
end
{% endmacro %}

{% macro map_country_name(column_name) %}
case upper(trim({{ column_name }}))
    when 'AT' then 'Austria'
    when 'BE' then 'Belgium'
    when 'BG' then 'Bulgaria'
    when 'CY' then 'Cyprus'
    when 'CZ' then 'Czech Republic'
    when 'DE' then 'Germany'
    when 'DK' then 'Denmark'
    when 'EE' then 'Estonia'
    when 'EL' then 'Greece'
    when 'ES' then 'Spain'
    when 'FI' then 'Finland'
    when 'FR' then 'France'
    when 'HR' then 'Croatia'
    when 'HU' then 'Hungary'
    when 'IE' then 'Ireland'
    when 'IT' then 'Italy'
    when 'LT' then 'Lithuania'
    when 'LU' then 'Luxembourg'
    when 'LV' then 'Latvia'
    when 'MT' then 'Malta'
    when 'NL' then 'Netherlands'
    when 'PL' then 'Poland'
    when 'PT' then 'Portugal'
    when 'RO' then 'Romania'
    when 'SE' then 'Sweden'
    when 'SI' then 'Slovenia'
    when 'SK' then 'Slovakia'
    when 'NO' then 'Norway'
    when 'CH' then 'Switzerland'
    when 'UK' then 'United Kingdom'
    when 'TR' then 'Turkey'
    when 'RS' then 'Serbia'
    when 'IS' then 'Iceland'
    when 'ME' then 'Montenegro'
    when 'MK' then 'North Macedonia'
    when 'AL' then 'Albania'
    when 'BA' then 'Bosnia and Herzegovina'
    when 'GR' then 'Greece'
    else coalesce(nullif(trim({{ column_name }}), ''), 'Unknown')
end
{% endmacro %}
