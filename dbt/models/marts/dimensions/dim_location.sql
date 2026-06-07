with raw_locations as (
    select
        {{ split_first('tal_location_nuts') }}     as nuts_code,
        {{ clean_text('iso_country_code', 'XX') }} as country_code,
        nullif({{ split_first('cae_town') }}, '')        as city_raw,
        nullif({{ split_first('cae_postal_code') }}, '') as postal_raw
    from {{ ref('stg_contract_award_notices') }}
    where nullif(trim(tal_location_nuts), '') is not null
      and {{ split_first('tal_location_nuts') }} ~ '^[A-Z]{2}[0-9A-Z]{0,3}$'
),

aggregated as (
    select
        nuts_code,
        country_code,
        mode() within group (order by city_raw)   as city,
        mode() within group (order by postal_raw) as postal_code
    from raw_locations
    group by nuts_code, country_code
),

deduped as (
    select distinct on (nuts_code)
        nuts_code,
        country_code,
        city,
        postal_code
    from aggregated
    order by nuts_code, country_code
)

select
    row_number() over (order by country_code, nuts_code)::int as location_key,
    nuts_code,
    country_code,
    {{ map_country_name('country_code') }} as country_name,
    city,
    postal_code
from deduped
