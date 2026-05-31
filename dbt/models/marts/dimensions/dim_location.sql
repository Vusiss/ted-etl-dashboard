with raw_locations as (
    -- Weź tylko PIERWSZY kod NUTS z pola wielowartościowego
    select distinct on (coalesce(nullif(trim(split_part(tal_location_nuts, '---', 1)), ''), 'XX'))
        coalesce(nullif(trim(split_part(tal_location_nuts, '---', 1)), ''), 'XX')  as nuts_code,
        coalesce(nullif(trim(iso_country_code), ''), 'XX')                          as country_code
    from {{ ref('stg_contract_award_notices') }}
    where tal_location_nuts is not null
      and trim(tal_location_nuts) != ''
    order by
        coalesce(nullif(trim(split_part(tal_location_nuts, '---', 1)), ''), 'XX'),
        coalesce(nullif(trim(iso_country_code), ''), 'XX')
),

final as (
    select
        row_number() over (order by country_code, nuts_code)::int  as location_key,
        nuts_code,
        country_code,
        {{ map_country_name('country_code') }}                      as country_name,
        case when length(nuts_code) >= 3 then left(nuts_code, 3) else nuts_code end  as nuts1_code,
        case when length(nuts_code) >= 4 then left(nuts_code, 4) else null end        as nuts2_code
    from raw_locations
)

select * from final
