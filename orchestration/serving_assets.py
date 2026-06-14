"""Serving-layer Dagster asset — copy the dbt marts from Cloud SQL into BigQuery.

Runs downstream of the whole dbt layer (ted_dbt_assets), so every job that
rebuilds marts also refreshes the BigQuery serving copy that Power BI Service
reads (no on-premises gateway needed). See pipeline/sync_marts_to_bigquery.py.
"""

import os

from dagster import AssetKey, MaterializeResult, MetadataValue, OpExecutionContext, asset

from .dbt_assets import ted_dbt_assets


@asset(
    key=AssetKey(["bigquery", "marts"]),
    deps=[ted_dbt_assets],
    group_name="serving",
    kinds={"dlt", "bigquery"},
)
def marts_in_bigquery(context: OpExecutionContext) -> MaterializeResult:
    """Sync the marts star schema (Cloud SQL) into BigQuery for Power BI Service.

    Only valid when the dbt layer built to the cloud (marts live in Cloud SQL):
    the sync always reads GCP_SQL_*, so building to the local Docker (DBT_TARGET
    != cloud) would copy stale Cloud SQL marts. Guarded explicitly.
    """
    if os.environ.get("DBT_TARGET", "dev") != "cloud":
        raise ValueError(
            "Sync do BigQuery wymaga DBT_TARGET=cloud — marts muszą być w Cloud SQL. "
            f"Aktualnie DBT_TARGET={os.environ.get('DBT_TARGET', 'dev')!r}."
        )

    # Imported lazily so the code location loads even if BigQuery extras are absent.
    from pipeline.sync_marts_to_bigquery import main as run_sync

    info = run_sync()
    context.log.info("Marts synced to BigQuery dataset %s", os.environ.get("BQ_DATASET", "ted_marts"))
    return MaterializeResult(
        metadata={
            "dataset": MetadataValue.text(os.environ.get("BQ_DATASET", "ted_marts")),
            "dlt_info": MetadataValue.text(str(info)),
        }
    )
