"""Dagster code location for the TED ETL pipeline.

Lineage: dlt raw ingestion (raw_assets) -> dbt staging + marts (dbt_assets).
Load with `dagster dev` (see pyproject.toml [tool.dagster]).
"""

from dagster import (
    AssetSelection,
    Definitions,
    DefaultScheduleStatus,
    RunConfig,
    ScheduleDefinition,
    define_asset_job,
    job,
)

from . import raw_assets
from .dbt_assets import (
    DbtBuildConfig,
    dbt_resource,
    drop_warehouse_schemas_op,
    ted_dbt_assets,
)
from .serving_assets import marts_in_bigquery

raw_layer = [
    raw_assets.contract_notices,
    raw_assets.contract_award_notices,
    raw_assets.cpv_codes,
]

# Full pipeline: re-ingest raw, then rebuild + test the warehouse.
full_refresh_job = define_asset_job("ted_full_refresh", selection=AssetSelection.all())

# Warehouse only: rebuild + test dbt without re-downloading the sources, then
# refresh the BigQuery serving copy.
dbt_build_job = define_asset_job(
    "ted_dbt_build",
    selection=AssetSelection.assets(ted_dbt_assets, marts_in_bigquery),
)

# Windowed warehouse build: same dbt assets (+ BigQuery sync), but only awards
# from 2018-2021 (forwarded as dbt --vars). Handy for a quick demo subset.
dbt_build_2018_2021_job = define_asset_job(
    "ted_dbt_build_2018_2021",
    selection=AssetSelection.assets(ted_dbt_assets, marts_in_bigquery),
    config=RunConfig(
        ops={"ted_dbt_assets": DbtBuildConfig(award_year_start=2018, award_year_end=2021)}
    ),
)


# Clean the warehouse for a quick test reset: drop staging + marts (raw kept), so
# the next dbt build re-creates them from scratch without re-ingesting sources.
@job(name="ted_clean_staging_marts")
def clean_staging_marts_job():
    drop_warehouse_schemas_op()

weekly_refresh = ScheduleDefinition(
    name="weekly_full_refresh",
    job=full_refresh_job,
    cron_schedule="0 3 * * 1",  # Mondays at 03:00
    default_status=DefaultScheduleStatus.STOPPED,
)

defs = Definitions(
    assets=[*raw_layer, ted_dbt_assets, marts_in_bigquery],
    resources={"dbt": dbt_resource},
    jobs=[full_refresh_job, dbt_build_job, dbt_build_2018_2021_job, clean_staging_marts_job],
    schedules=[weekly_refresh],
)
