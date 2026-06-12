with source as (
    select * from {{ source('raw', 'contract_award_notices') }}
),

typed as (
    select
        trim(id_notice_can) as id_notice_can,
        trim(id_award)      as id_award,

        {{ parse_ted_date('dt_dispatch') }} as dt_dispatch,
        {{ parse_ted_date('dt_award') }}    as dt_award,

        trim(cae_name)          as cae_name,
        trim(cae_type)          as cae_type,
        trim(main_activity)     as main_activity,
        trim(iso_country_code)  as iso_country_code,
        trim(tal_location_nuts) as tal_location_nuts,
        trim(cae_town)          as cae_town,
        trim(cae_postal_code)   as cae_postal_code,

        trim(cpv)             as cpv,
        trim(additional_cpvs) as additional_cpvs,

        trim(win_name)             as win_name,
        trim(win_country_code)     as win_country_code,
        trim(b_contractor_sme)     as b_contractor_sme,
        trim(b_awarded_to_a_group) as b_awarded_to_a_group,

        coalesce(
            {{ parse_money('award_value_euro') }},
            {{ parse_money('award_value_euro_fin_1') }}
        )                                          as award_value_euro,
        {{ parse_money('award_est_value_euro') }}  as award_est_value_euro,
        case
            when nullif(trim(number_offers), '') is not null
             and trim(number_offers)::int >= 0
            then trim(number_offers)::smallint
        end                                        as number_offers,

        trim(cancelled)         as cancelled,
        trim(info_on_non_award) as info_on_non_award,
        trim(b_subcontracted)   as b_subcontracted,
        trim(b_eu_funds)        as b_eu_funds,
        trim(b_fra_agreement)   as b_fra_agreement,
        trim(b_gpa)             as b_gpa,

        trim(top_type)         as top_type,
        trim(type_of_contract) as type_of_contract,
        trim(crit_code)        as crit_code
    from source
),

final as (
    select
        *,
        case
            when dt_award - dt_dispatch >= 0
            then (dt_award - dt_dispatch)::smallint
        end as days_to_award
    from typed
    -- Optional award-year window. Without the vars the model loads every year
    -- (full ETL run); pass e.g. --vars '{award_year_start: 2018, award_year_end: 2021}'
    -- to scope the whole star schema (fact + CAN-derived dims) to that window.
    {%- set yr_start = var('award_year_start', none) %}
    {%- set yr_end   = var('award_year_end', none) %}
    {%- if yr_start is not none or yr_end is not none %}
    where dt_award is not null
      {%- if yr_start is not none %}
      and extract(year from dt_award) >= {{ yr_start }}
      {%- endif %}
      {%- if yr_end is not none %}
      and extract(year from dt_award) <= {{ yr_end }}
      {%- endif %}
    {%- endif %}
)

select * from final
