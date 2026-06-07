with source as (
    select * from {{ source('raw', 'cpv_codes') }}
),

cleaned as (
    select
        trim(code) as cpv_code_raw,
        trim(en)   as cpv_name_en,
        trim(pl)   as cpv_name_pl,
        trim(de)   as cpv_name_de,
        trim(fr)   as cpv_name_fr,
        trim(source_sheet) as source_sheet
    from source
    where nullif(trim(code), '') is not null
      and length(trim(code)) >= 9
)

select * from cleaned
