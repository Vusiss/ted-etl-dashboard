with raw_buyers as (
    select distinct
        coalesce(nullif(trim(cae_name), ''), 'Nieznana instytucja') as buyer_name,
        coalesce(nullif(trim(iso_country_code), ''), 'XX')          as country_code,
        trim(cae_type)                                               as cae_type_raw,
        trim(main_activity)                                          as main_activity_raw,
        trim(tal_location_nuts)                                      as nuts_code_raw
    from {{ ref('stg_contract_award_notices') }}
),

-- W przypadku duplikatów nazwy + kraju weź pierwszy wiersz wg cae_type
deduped as (
    select distinct on (buyer_name, country_code)
        buyer_name,
        country_code,
        cae_type_raw,
        main_activity_raw,
        nuts_code_raw
    from raw_buyers
    order by buyer_name, country_code, cae_type_raw
),

with_key as (
    select
        row_number() over (order by country_code, buyer_name)::int  as buyer_key,
        buyer_name,
        {{ map_cae_type('cae_type_raw') }}                          as buyer_type,
        cae_type_raw                                                 as buyer_type_code,
        {{ map_main_activity('main_activity_raw') }}                 as main_activity,
        country_code,
        {{ map_country_name('country_code') }}                       as country_name,
        coalesce(
            nullif(trim(split_part(nuts_code_raw, '---', 1)), ''),
            'XX'
        )                                                            as nuts_code
    from deduped
)

select * from with_key
