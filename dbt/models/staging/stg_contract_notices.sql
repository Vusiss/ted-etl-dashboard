with source as (
    select * from {{ source('raw', 'contract_notices') }}
),

cleaned as (
    select
        -- identyfikatory
        trim(id_notice_cn)                                          as id_notice_cn,
        trim(future_can_id)                                         as future_can_id,

        -- daty
        case
            when trim(dt_dispatch) is not null and trim(dt_dispatch) != ''
            then to_date(trim(dt_dispatch), 'DD/MM/YY')
        end                                                         as dt_dispatch,

        -- nabywca
        trim(cae_name)                                              as cae_name,
        trim(cae_type)                                              as cae_type,
        trim(main_activity)                                         as main_activity,
        trim(iso_country_code)                                      as iso_country_code,
        trim(tal_location_nuts)                                     as tal_location_nuts,

        -- produkt
        trim(cpv)                                                   as cpv,
        trim(additional_cpvs)                                       as additional_cpvs,

        -- wartość szacunkowa
        case
            when trim(value_euro) is not null
             and trim(value_euro) != ''
             and trim(value_euro)::numeric > 0
            then trim(value_euro)::numeric(20,4)
            when trim(value_euro_fin_1) is not null
             and trim(value_euro_fin_1) != ''
             and trim(value_euro_fin_1)::numeric > 0
            then trim(value_euro_fin_1)::numeric(20,4)
        end                                                         as value_euro,

        -- procedura
        trim(type_of_contract)                                      as type_of_contract,
        trim(top_type)                                              as top_type,
        trim(crit_code)                                             as crit_code,
        trim(b_gpa)                                                 as b_gpa,
        trim(b_eu_funds)                                            as b_eu_funds,
        trim(b_fra_agreement)                                       as b_fra_agreement,
        trim(cancelled)                                             as cancelled,

        -- kontekst ogłoszenia
        trim(year)                                                  as year

    from source
)

select * from cleaned
