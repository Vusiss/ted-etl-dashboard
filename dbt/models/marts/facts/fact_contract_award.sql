with base as (
    select *
    from {{ ref('stg_contract_award_notices') }}
    where
        -- Tylko udzielone zamówienia (nie anulowane, nie nieudzielone)
        (cancelled is null or cancelled = '0')
        and info_on_non_award is null
        and id_award is not null
        and trim(id_award) != ''
),

-- Wyciągnij pierwszy CPV (przed ---)
with_cpv as (
    select
        *,
        left(
            trim(split_part(coalesce(cpv, ''), '---', 1)),
            8
        )                                                           as cpv_first_8,
        trim(split_part(coalesce(win_name, ''), '---', 1))         as win_name_first,
        trim(split_part(coalesce(tal_location_nuts, ''), '---', 1)) as nuts_first
    from base
),

-- Lookup kluczy surogatowych
with_keys as (
    select
        row_number() over (order by c.id_award)::bigint            as award_key,

        coalesce(dd.date_key, 19000101)                            as date_key,
        coalesce(db.buyer_key, -1)                                 as buyer_key,
        coalesce(ds.supplier_key, -1)                              as supplier_key,
        coalesce(dp.product_key, -1)                               as product_key,
        coalesce(dl.location_key, -1)                              as location_key,

        -- identyfikatory naturalne (do diagnostyki)
        c.id_award,
        c.id_notice_can,

        -- miary
        c.award_value_euro,
        c.award_est_value_euro,
        c.number_offers,
        c.days_to_award,

        -- flagi jako czytelne wartości
        case c.b_subcontracted when 'Y' then 'Yes' when 'N' then 'No' else 'Unknown' end  as subcontracted,
        case c.b_eu_funds       when 'Y' then 'Yes' when 'N' then 'No' else 'Unknown' end  as eu_funds,
        case c.b_fra_agreement  when 'Y' then 'Yes' when 'N' then 'No' else 'Unknown' end  as fra_agreement,
        case c.b_gpa            when 'Y' then 'Yes' when 'N' then 'No' else 'Unknown' end  as gpa_covered,

        -- mapowania kodów
        case c.top_type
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
            else coalesce(nullif(trim(c.top_type), ''), 'Not specified')
        end                                                                                 as procedure_type,

        case c.type_of_contract
            when 'W' then 'Works'
            when 'U' then 'Supplies'
            when 'S' then 'Services'
            else 'Not specified'
        end                                                                                 as contract_type,

        case c.crit_code
            when 'M' then 'Lowest price'
            when 'V' then 'Best price-quality ratio'
            when 'L' then 'Other criteria'
            else 'Not specified'
        end                                                                                 as award_criteria

    from with_cpv c

    -- DIM_Date — na datę udzielenia zamówienia
    left join {{ ref('dim_date') }} dd
        on dd.full_date = c.dt_award

    -- DIM_Buyer — na nabywcę (cae_name + kraj)
    left join {{ ref('dim_buyer') }} db
        on db.buyer_name = coalesce(nullif(trim(c.cae_name), ''), 'Nieznana instytucja')
       and db.country_code = coalesce(nullif(trim(c.iso_country_code), ''), 'XX')

    -- DIM_Supplier — na pierwszego wykonawcę
    left join {{ ref('dim_supplier') }} ds
        on ds.supplier_name    = coalesce(nullif(c.win_name_first, ''), 'Unknown Supplier')
       and ds.supplier_country = coalesce(
               nullif(trim(split_part(coalesce(c.win_country_code, ''), '---', 1)), ''),
               'XX'
           )

    -- DIM_Product — na pierwszy kod CPV
    left join {{ ref('dim_product') }} dp
        on dp.cpv_code = case
            when c.cpv_first_8 ~ '^[0-9]{8}$'
            then c.cpv_first_8::integer
            else null
           end

    -- DIM_Location — na pierwszy kod NUTS
    left join {{ ref('dim_location') }} dl
        on dl.nuts_code = coalesce(nullif(c.nuts_first, ''), 'XX')
)

select * from with_keys
