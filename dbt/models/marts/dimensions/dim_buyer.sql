with exploded as (
    select
        trim(b)                 as buyer_name_raw,
        {{ clean_text('iso_country_code', 'XX') }} as country_code,
        trim(cae_type)          as cae_type_raw,
        trim(main_activity)     as main_activity_raw
    from {{ ref('stg_contract_award_notices') }},
    lateral unnest({{ multivalue_array('cae_name', 'Unknown Institution') }}) as t(b)
    where nullif(trim(b), '') is not null
),

normalized as (
    select distinct
        coalesce(
            nullif({{ normalize_entity_name('buyer_name_raw') }}, ''),
            'Unknown Institution'
        ) as buyer_name,
        country_code,
        cae_type_raw,
        main_activity_raw
    from exploded
),

deduped as (
    select distinct on (buyer_name, country_code)
        buyer_name,
        country_code,
        cae_type_raw,
        main_activity_raw
    from normalized
    order by buyer_name, country_code, cae_type_raw
)

select
    row_number() over (order by country_code, buyer_name)::int as buyer_key,
    buyer_name,
    {{ map_buyer_type('cae_type_raw') }}        as buyer_type,
    {{ map_main_activity('main_activity_raw') }} as main_activity,
    country_code,
    {{ map_country_name('country_code') }}       as country_name
from deduped
