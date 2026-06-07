with cpv_base as (
    select
        left(cpv_code_raw, 8)          as cpv_code_str,
        left(cpv_code_raw, 8)::integer as cpv_code,
        left(cpv_code_raw, 2)          as cpv_division,
        left(cpv_code_raw, 3)          as cpv_group,
        left(cpv_code_raw, 4)          as cpv_class,
        left(cpv_code_raw, 5)          as cpv_category,
        {{ clean_text('cpv_name_en', 'No description') }} as cpv_name
    from {{ ref('stg_cpv_codes') }}
    where cpv_code_raw ~ '^[0-9]{8}'
),

division_names as ( {{ cpv_level_name(2) }} ),
group_names    as ( {{ cpv_level_name(3) }} ),
class_names    as ( {{ cpv_level_name(4) }} ),
category_names as ( {{ cpv_level_name(5) }} )

select
    row_number() over (order by b.cpv_code)::int as product_key,

    b.cpv_division,
    b.cpv_group,
    b.cpv_class,
    b.cpv_category,
    b.cpv_code,

    coalesce(d.level_name,   'Unknown') as division_name,
    coalesce(g.level_name,   'Unknown') as group_name,
    coalesce(c.level_name,   'Unknown') as class_name,
    coalesce(cat.level_name, 'Unknown') as category_name,
    b.cpv_name
from cpv_base b
left join division_names d   on d.level_code   = b.cpv_division
left join group_names    g   on g.level_code   = b.cpv_group
left join class_names    c   on c.level_code   = b.cpv_class
left join category_names cat on cat.level_code = b.cpv_category
