with cpv_base as (
    select
        -- Wytnij 8-cyfrowy kod (pomijamy znak kontrolny np. "79411000-8" → "79411000")
        left(cpv_code_raw, 8)                       as cpv_code_str,
        left(cpv_code_raw, 8)::integer              as cpv_code,
        left(cpv_code_raw, 2)                       as cpv_division,
        left(cpv_code_raw, 3)                       as cpv_group,
        left(cpv_code_raw, 4)                       as cpv_class,
        left(cpv_code_raw, 5)                       as cpv_category,
        coalesce(nullif(trim(cpv_name_en), ''), 'No description') as cpv_name_en,
        coalesce(nullif(trim(cpv_name_pl), ''), 'Brak opisu')     as cpv_name_pl
    from {{ ref('stg_cpv_codes') }}
    where cpv_code_raw ~ '^[0-9]{8}'
),

-- Nazwy poziomów hierarchii przez self-join na pierwszym wpisie w danej grupie
division_names as (
    select distinct on (left(cpv_code_str, 2))
        left(cpv_code_str, 2)   as division_code,
        cpv_name_en             as division_name_en
    from cpv_base
    where right(cpv_code_str, 6) = '000000'
    order by left(cpv_code_str, 2), cpv_code
),

group_names as (
    select distinct on (left(cpv_code_str, 3))
        left(cpv_code_str, 3)   as group_code,
        cpv_name_en             as group_name_en
    from cpv_base
    where right(cpv_code_str, 5) = '00000'
    order by left(cpv_code_str, 3), cpv_code
),

class_names as (
    select distinct on (left(cpv_code_str, 4))
        left(cpv_code_str, 4)   as class_code,
        cpv_name_en             as class_name_en
    from cpv_base
    where right(cpv_code_str, 4) = '0000'
    order by left(cpv_code_str, 4), cpv_code
),

final as (
    select
        row_number() over (order by b.cpv_code)::int  as product_key,
        b.cpv_code,
        b.cpv_division,
        coalesce(d.division_name_en, 'Unknown')        as cpv_division_name,
        b.cpv_group,
        coalesce(g.group_name_en, 'Unknown')           as cpv_group_name,
        b.cpv_class,
        coalesce(c.class_name_en, 'Unknown')           as cpv_class_name,
        b.cpv_category,
        b.cpv_name_en,
        b.cpv_name_pl
    from cpv_base b
    left join division_names d on d.division_code = b.cpv_division
    left join group_names    g on g.group_code    = b.cpv_group
    left join class_names    c on c.class_code    = b.cpv_class
)

select * from final
