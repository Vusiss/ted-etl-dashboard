"""dbt-layer Dagster assets — staging views and marts star schema.

`dbt build` runs every model and its schema tests in one pass. dbt sources are
remapped to the ["raw", <table>] asset keys produced by raw_assets.py so the dlt
ingestion assets become the upstream dependencies of the staging models.
"""

import json
import os
from pathlib import Path
from typing import Any, Mapping

# dbt/dlt target switch: 'cloud' routes the whole pipeline to GCP Cloud SQL,
# anything else (default) stays on the local Docker Postgres.
DBT_TARGET = os.environ.get("DBT_TARGET", "dev")

from dagster import AssetKey, Config, OpExecutionContext, op
from dagster_dbt import DagsterDbtTranslator, DbtCliResource, DbtProject, dbt_assets

REPO_ROOT = Path(__file__).resolve().parent.parent
DBT_PROJECT_DIR = REPO_ROOT / "dbt"

ted_dbt_project = DbtProject(
    project_dir=DBT_PROJECT_DIR,
    profiles_dir=DBT_PROJECT_DIR,
)
ted_dbt_project.prepare_if_dev()

dbt_resource = DbtCliResource(project_dir=ted_dbt_project)


class TedDbtTranslator(DagsterDbtTranslator):
    """Map dbt sources to the dlt raw asset keys (["raw", <table>])."""

    def get_asset_key(self, dbt_resource_props: Mapping[str, Any]) -> AssetKey:
        if dbt_resource_props["resource_type"] == "source":
            return AssetKey([dbt_resource_props["source_name"], dbt_resource_props["name"]])
        return super().get_asset_key(dbt_resource_props)


class DbtBuildConfig(Config):
    """Optional award-year window forwarded to dbt as --vars.

    Drives the filter in stg_contract_award_notices (extract(year from dt_award)),
    which propagates to the fact and all CAN-derived dimensions. Leave both unset
    for a full load (all years).
    """

    award_year_start: int | None = None
    award_year_end: int | None = None


@dbt_assets(manifest=ted_dbt_project.manifest_path, dagster_dbt_translator=TedDbtTranslator())
def ted_dbt_assets(context: OpExecutionContext, dbt: DbtCliResource, config: DbtBuildConfig):
    args = ["build", "--target", DBT_TARGET]
    dbt_vars = {
        key: value
        for key, value in (
            ("award_year_start", config.award_year_start),
            ("award_year_end", config.award_year_end),
        )
        if value is not None
    }
    if dbt_vars:
        args += ["--vars", json.dumps(dbt_vars)]
    yield from dbt.cli(args, context=context).stream()


@op(name="drop_warehouse_schemas")
def drop_warehouse_schemas_op(context: OpExecutionContext, dbt: DbtCliResource) -> None:
    """Drop the dbt-managed staging + marts schemas; leave raw (dlt) intact.

    Runs the drop_warehouse_schemas dbt macro so a test rebuild can start from a
    clean warehouse without re-ingesting the raw layer.
    """
    context.log.info("Dropping warehouse schemas staging + marts (raw untouched) on target=%s", DBT_TARGET)
    dbt.cli(["run-operation", "drop_warehouse_schemas", "--target", DBT_TARGET]).wait()




