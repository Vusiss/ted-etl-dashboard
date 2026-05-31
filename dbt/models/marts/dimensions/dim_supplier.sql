with exploded as (
    select
        trim(w)                                                       as supplier_name_raw,
        trim(c)                                                       as supplier_country_raw,
        b_contractor_sme,
        b_awarded_to_a_group
    from {{ ref('stg_contract_award_notices') }},
    lateral unnest(
        string_to_array(nullif(trim(win_name), ''), '---'),
        string_to_array(nullif(trim(win_country_code), ''), '---')
    ) as t(w, c)
    where win_name is not null and trim(win_name) != ''
),

cleaned as (
    select
        coalesce(nullif(supplier_name_raw, ''), 'Unknown Supplier')   as supplier_name,
        coalesce(nullif(supplier_country_raw, ''), 'XX')               as supplier_country,
        -- entity_type: konsorcjum > MŚP > duże przedsiębiorstwo
        case
            when trim(b_awarded_to_a_group) = 'Y' then 'Consortium / Group'
            when trim(b_contractor_sme)     = 'Y' then 'SME (Small & Medium Enterprise)'
            when trim(b_contractor_sme)     = 'N' then 'Large Enterprise'
            else 'Unknown'
        end                                                            as entity_type,
        case
            when trim(b_contractor_sme) = 'Y' then 'Yes'
            when trim(b_contractor_sme) = 'N' then 'No'
            else 'Unknown'
        end                                                            as is_sme
    from exploded
),

deduped as (
    select distinct on (supplier_name, supplier_country)
        supplier_name,
        supplier_country,
        entity_type,
        is_sme
    from cleaned
    order by supplier_name, supplier_country, entity_type
),

with_key as (
    select
        row_number() over (order by supplier_country, supplier_name)::int as supplier_key,
        supplier_name,
        supplier_country,
        {{ map_country_name('supplier_country') }}                         as supplier_country_name,
        entity_type,
        is_sme
    from deduped
)

select * from with_key
