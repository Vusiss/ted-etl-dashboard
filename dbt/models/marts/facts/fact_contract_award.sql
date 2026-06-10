with cn_lookup as (
    select distinct on (future_can_id)
        future_can_id,
        dt_dispatch as cn_dispatch_date,
        b_recurrent_procurement,
        b_renewals
    from {{ ref('stg_contract_notices') }}
    where nullif(trim(future_can_id), '') is not null
    order by future_can_id, dt_dispatch
),

awarded as (
    select *
    from {{ ref('stg_contract_award_notices') }}
    where (cancelled is null or cancelled = '0')
      and info_on_non_award is null
      and nullif(trim(id_award), '') is not null
),

with_first_values as (
    select
        *,
        left({{ split_first('cpv') }}, 8)      as cpv_first_8,
        {{ split_first('win_name') }}          as win_name_first,
        {{ split_first('tal_location_nuts') }} as nuts_first
    from awarded
),

with_buyers as (
    select
        c.*,
        {{ normalize_entity_name('trim(b)') }} as buyer_name_split,
        count(*) over (partition by c.id_award, c.id_notice_can) as buyer_count
    from with_first_values c,
    lateral unnest({{ multivalue_array('c.cae_name', 'Unknown Institution') }}) as t(b)
    where nullif(trim(b), '') is not null
)

select
    row_number() over (order by c.id_award, c.buyer_name_split)::bigint as award_key,

    coalesce(dd.date_key, 19000101) as date_key,
    coalesce(db.buyer_key, -1)      as buyer_key,
    coalesce(ds.supplier_key, -1)   as supplier_key,
    coalesce(dp.product_key, -1)    as product_key,
    coalesce(dl.location_key, -1)   as location_key,

    c.id_award,
    c.id_notice_can,

    c.award_value_euro     / c.buyer_count as award_value_euro,
    c.award_est_value_euro / c.buyer_count as award_est_value_euro,
    c.number_offers,
    c.days_to_award,
    case
        when cn.cn_dispatch_date is not null
         and c.dt_award is not null
         and (c.dt_award - cn.cn_dispatch_date) between 0 and 2191
        then (c.dt_award - cn.cn_dispatch_date)::smallint
    end as notice_to_award_days,

    {{ yes_no('c.b_subcontracted') }}      as subcontracted,
    {{ yes_no('c.b_eu_funds') }}           as eu_funds,
    {{ yes_no('c.b_fra_agreement') }}      as fra_agreement,
    {{ yes_no('c.b_gpa') }}                as gpa_covered,
    {{ yes_no('c.b_awarded_to_a_group') }} as awarded_to_group,

    {{ yes_no('cn.b_recurrent_procurement') }} as recurrent_procurement,
    {{ yes_no('cn.b_renewals') }}              as renewals_allowed,

    {{ map_procedure_type('c.top_type') }}        as procedure_type,
    {{ map_contract_type('c.type_of_contract') }} as contract_type,
    {{ map_award_criteria('c.crit_code') }}       as award_criteria

from with_buyers c

left join {{ ref('dim_date') }} dd
    on dd.full_date = c.dt_award

left join {{ ref('dim_buyer') }} db
    on db.buyer_name   = coalesce(nullif(c.buyer_name_split, ''), 'Unknown Institution')
   and db.country_code = {{ clean_text('c.iso_country_code', 'XX') }}

left join {{ ref('dim_supplier') }} ds
    on ds.supplier_name    = coalesce(nullif({{ normalize_entity_name('c.win_name_first') }}, ''), 'Unknown Supplier')
   and ds.supplier_country = coalesce(nullif({{ split_first('c.win_country_code') }}, ''), 'XX')

left join {{ ref('dim_product') }} dp
    on dp.cpv_code = case when c.cpv_first_8 ~ '^[0-9]{8}$' then c.cpv_first_8::integer end

left join {{ ref('dim_location') }} dl
    on dl.nuts_code = coalesce(nullif(c.nuts_first, ''), 'XX')

left join cn_lookup cn
    on cn.future_can_id = c.id_notice_can
