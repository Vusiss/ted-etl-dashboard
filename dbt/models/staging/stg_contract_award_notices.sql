with source as (
    select * from {{ source('raw', 'contract_award_notices') }}
),

cleaned as (
    select
        -- identyfikatory
        trim(id_notice_can)                                     as id_notice_can,
        trim(id_award)                                          as id_award,

        -- daty (format DD/MM/YY → DATE)
        case
            when trim(dt_dispatch) is not null and trim(dt_dispatch) != ''
            then to_date(trim(dt_dispatch), 'DD/MM/YY')
        end                                                     as dt_dispatch,

        case
            when trim(dt_award) is not null and trim(dt_award) != ''
            then to_date(trim(dt_award), 'DD/MM/YY')
        end                                                     as dt_award,

        -- czas rozstrzygnięcia (dni); ujemne → NULL (błędy danych)
        case
            when trim(dt_award) is not null and trim(dt_award) != ''
             and trim(dt_dispatch) is not null and trim(dt_dispatch) != ''
             and to_date(trim(dt_award), 'DD/MM/YY')
               - to_date(trim(dt_dispatch), 'DD/MM/YY') >= 0
            then (
                to_date(trim(dt_award), 'DD/MM/YY')
              - to_date(trim(dt_dispatch), 'DD/MM/YY')
            )::smallint
        end                                                     as days_to_award,

        -- nabywca
        trim(cae_name)                                          as cae_name,
        trim(cae_type)                                          as cae_type,
        trim(main_activity)                                     as main_activity,
        trim(iso_country_code)                                  as iso_country_code,
        trim(tal_location_nuts)                                 as tal_location_nuts,

        -- produkt / lokalizacja
        trim(cpv)                                               as cpv,
        trim(additional_cpvs)                                   as additional_cpvs,

        -- wykonawca (wielowartościowe, rozdzielone ---)
        trim(win_name)                                          as win_name,
        trim(win_country_code)                                  as win_country_code,
        trim(b_contractor_sme)                                  as b_contractor_sme,
        trim(b_awarded_to_a_group)                              as b_awarded_to_a_group,

        -- miary finansowe
        case
            when trim(award_value_euro) is not null
             and trim(award_value_euro) != ''
             and trim(award_value_euro)::numeric > 0
            then trim(award_value_euro)::numeric(20,4)
            when trim(award_value_euro_fin_1) is not null
             and trim(award_value_euro_fin_1) != ''
             and trim(award_value_euro_fin_1)::numeric > 0
            then trim(award_value_euro_fin_1)::numeric(20,4)
        end                                                     as award_value_euro,

        case
            when trim(award_est_value_euro) is not null
             and trim(award_est_value_euro) != ''
             and trim(award_est_value_euro)::numeric > 0
            then trim(award_est_value_euro)::numeric(20,4)
        end                                                     as award_est_value_euro,

        case
            when trim(number_offers) is not null
             and trim(number_offers) != ''
             and trim(number_offers)::int >= 0
            then trim(number_offers)::smallint
        end                                                     as number_offers,

        -- flagi (oryginalne wartości Y/N/0/1)
        trim(cancelled)                                         as cancelled,
        trim(info_on_non_award)                                 as info_on_non_award,
        trim(b_subcontracted)                                   as b_subcontracted,
        trim(b_eu_funds)                                        as b_eu_funds,
        trim(b_fra_agreement)                                   as b_fra_agreement,
        trim(b_gpa)                                             as b_gpa,

        -- typ procedury i kontraktu
        trim(top_type)                                          as top_type,
        trim(type_of_contract)                                  as type_of_contract,
        trim(crit_code)                                         as crit_code

    from source
)

select * from cleaned
