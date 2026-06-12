{{
    config(
        materialized='table',
        schema='marts',
        indexes=[{'columns': ['future_can_id'], 'unique': True}],
    )
}}

-- One row per future_can_id: the earliest-dispatched Contract Notice that points
-- to a future award. Materialized as an indexed table (unique on future_can_id)
-- so fact_contract_award joins it with a fast keyed lookup instead of nesting a
-- loop over the full ~7.7M-row stg_contract_notices view (the old plan collapsed
-- to a near-cartesian Nested Loop because the planner under-estimated the fact
-- side and never built a hash/merge join).

select distinct on (future_can_id)
    future_can_id,
    dt_dispatch as cn_dispatch_date,
    b_recurrent_procurement,
    b_renewals
from {{ ref('stg_contract_notices') }}
where nullif(trim(future_can_id), '') is not null
order by future_can_id, dt_dispatch
