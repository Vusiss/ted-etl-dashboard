with calendar as (
    select
        generate_series(
            '2014-01-01'::date,
            '2024-12-31'::date,
            '1 day'::interval
        )::date as full_date
),

enriched as (
    select
        to_char(full_date, 'YYYYMMDD')::int        as date_key,
        full_date,
        extract(year    from full_date)::smallint  as year,
        'Q' || extract(quarter from full_date)::int as quarter,
        extract(quarter from full_date)::smallint  as quarter_num,
        extract(month   from full_date)::smallint  as month_num,
        to_char(full_date, 'Month')                as month_name,
        to_char(full_date, 'Mon')                  as month_name_short,
        extract(dow     from full_date)::smallint  as day_of_week_num,
        to_char(full_date, 'Day')                  as day_of_week_name,
        case when extract(dow from full_date) in (0, 6) then 'Yes' else 'No' end as is_weekend
    from calendar
),

sentinel as (
    select
        19000101       as date_key,
        null::date     as full_date,
        null::smallint as year,
        null::varchar  as quarter,
        null::smallint as quarter_num,
        null::smallint as month_num,
        null::varchar  as month_name,
        null::varchar  as month_name_short,
        null::smallint as day_of_week_num,
        null::varchar  as day_of_week_name,
        null::varchar  as is_weekend
)

select * from enriched
union all
select * from sentinel
