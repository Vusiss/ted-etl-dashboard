with dates as (
    -- Zakres 2014-2024 pokrywa wszystkie daty DT_AWARD i DT_DISPATCH w TED
    select
        generate_series(
            '2014-01-01'::date,
            '2024-12-31'::date,
            '1 day'::interval
        )::date as full_date
),

calendar as (
    select
        to_char(full_date, 'YYYYMMDD')::int                                  as date_key,
        full_date,
        extract(year    from full_date)::smallint                            as year,
        ('Q' || extract(quarter from full_date)::int)                        as quarter,
        extract(quarter from full_date)::smallint                            as quarter_num,
        extract(month   from full_date)::smallint                            as month_num,
        to_char(full_date, 'Month')                                          as month_name,
        extract(dow     from full_date)::smallint                            as day_of_week_num,
        to_char(full_date, 'Day')                                            as day_of_week_name,
        case
            when extract(dow from full_date) in (0, 6) then 'Yes'
            else 'No'
        end                                                                  as is_weekend
    from dates
),

-- Sentinel row dla zamówień z brakującą/nieprawidłową datą
sentinel as (
    select
        19000101                                                             as date_key,
        null::date                                                           as full_date,
        null::smallint                                                       as year,
        null::varchar                                                        as quarter,
        null::smallint                                                       as quarter_num,
        null::smallint                                                       as month_num,
        null::varchar                                                        as month_name,
        null::smallint                                                       as day_of_week_num,
        null::varchar                                                        as day_of_week_name,
        null::varchar                                                        as is_weekend
)

select * from calendar
union all
select * from sentinel
