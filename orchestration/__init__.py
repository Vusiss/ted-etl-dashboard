"""Dagster code location for the TED ETL pipeline.

Lineage: dlt raw ingestion (raw_assets) -> dbt staging + marts (dbt_assets).
Load with `dagster dev` (see pyproject.toml [tool.dagster]).
"""

from dagster import (
    AssetSelection,
    Definitions,
    DefaultScheduleStatus,
    ScheduleDefinition,
    define_asset_job,
)

from . import raw_assets
from .dbt_assets import dbt_resource, ted_dbt_assets

raw_layer = [
    raw_assets.contract_notices,
    raw_assets.contract_award_notices,
    raw_assets.cpv_codes,
]

# Full pipeline: re-ingest raw, then rebuild + test the warehouse.
full_refresh_job = define_asset_job("ted_full_refresh", selection=AssetSelection.all())

# Warehouse only: rebuild + test dbt without re-downloading the sources.
dbt_build_job = define_asset_job(
    "ted_dbt_build",
    selection=AssetSelection.assets(ted_dbt_assets),
)

weekly_refresh = ScheduleDefinition(
    name="weekly_full_refresh",
    job=full_refresh_job,
    cron_schedule="0 3 * * 1",  # Mondays at 03:00
    default_status=DefaultScheduleStatus.STOPPED,
)

defs = Definitions(
    assets=[*raw_layer, ted_dbt_assets],
    resources={"dbt": dbt_resource},
    jobs=[full_refresh_job, dbt_build_job],
    schedules=[weekly_refresh],
)
