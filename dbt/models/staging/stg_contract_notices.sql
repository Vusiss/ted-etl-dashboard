with source as (
    select * from {{ source('raw', 'contract_notices') }}
),

cleaned as (
    select
        trim(id_notice_cn)  as id_notice_cn,
        trim(future_can_id) as future_can_id,

        {{ parse_ted_date('dt_dispatch') }} as dt_dispatch,

        trim(cae_name)          as cae_name,
        trim(cae_type)          as cae_type,
        trim(main_activity)     as main_activity,
        trim(iso_country_code)  as iso_country_code,
        trim(tal_location_nuts) as tal_location_nuts,

        trim(cpv)             as cpv,
        trim(additional_cpvs) as additional_cpvs,

        coalesce(
            {{ parse_money('value_euro') }},
            {{ parse_money('value_euro_fin_1') }}
        ) as value_euro,

        trim(type_of_contract) as type_of_contract,
        trim(top_type)         as top_type,
        trim(crit_code)        as crit_code,
        trim(b_gpa)                    as b_gpa,
        trim(b_eu_funds)               as b_eu_funds,
        trim(b_fra_agreement)          as b_fra_agreement,
        trim(b_recurrent_procurement)  as b_recurrent_procurement,
        trim(b_renewals)               as b_renewals,
        trim(cancelled)                as cancelled,
        trim(year)                     as year
    from source
)

select * from cleaned
