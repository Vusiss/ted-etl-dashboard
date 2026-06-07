"""dbt-layer Dagster assets — staging views and marts star schema.

`dbt build` runs every model and its schema tests in one pass. dbt sources are
remapped to the ["raw", <table>] asset keys produced by raw_assets.py so the dlt
ingestion assets become the upstream dependencies of the staging models.
"""

from pathlib import Path
from typing import Any, Mapping

from dagster import AssetKey, OpExecutionContext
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


@dbt_assets(manifest=ted_dbt_project.manifest_path, dagster_dbt_translator=TedDbtTranslator())
def ted_dbt_assets(context: OpExecutionContext, dbt: DbtCliResource):
    yield from dbt.cli(["build"], context=context).stream()
