"""Raw-layer Dagster assets — ingest TED sources into PostgreSQL `raw` schema.

Each asset runs one dlt resource (reused from pipeline/ted_raw_load.py) and is
keyed as ["raw", <table>] so it lines up with the dbt sources declared in
dbt/models/sources.yml, giving end-to-end lineage raw -> staging -> marts.
"""

import os
from urllib.parse import quote_plus

import dlt
from dagster import AssetKey, MaterializeResult, MetadataValue, OpExecutionContext, asset

from pipeline.ted_raw_load import SOURCES, cpv_codes as cpv_codes_resource, csv_zip_resource

RAW_SCHEMA = "raw"


def _postgres_destination():
    """Build a dlt postgres destination, switching local<->cloud by DBT_TARGET.

    DBT_TARGET=cloud routes ingestion to GCP Cloud SQL (GCP_SQL_* vars, SSL
    required); anything else (default 'dev') uses the local Docker Postgres
    (POSTGRES_* vars). Keeps dlt and dbt pointed at the same database. Passwords
    are URL-encoded because the Cloud SQL one contains URL-reserved characters.
    """
    if os.environ.get("DBT_TARGET", "dev") == "cloud":
        user = os.environ["GCP_SQL_USER"]
        password = quote_plus(os.environ["GCP_SQL_PASSWORD"])
        host = os.environ["GCP_SQL_HOST"]
        port = os.environ.get("GCP_SQL_PORT", "5432")
        dbname = os.environ["GCP_SQL_DB"]
        return dlt.destinations.postgres(
            f"postgresql://{user}:{password}@{host}:{port}/{dbname}?sslmode=require"
        )
    user = os.environ["POSTGRES_USER"]
    password = quote_plus(os.environ["POSTGRES_PASSWORD"])
    host = os.environ.get("POSTGRES_HOST", "localhost")
    port = os.environ.get("POSTGRES_PORT", "5432")
    dbname = os.environ["POSTGRES_DB"]
    return dlt.destinations.postgres(f"postgresql://{user}:{password}@{host}:{port}/{dbname}")


def _load(context: OpExecutionContext, resource, table: str) -> MaterializeResult:
    """Run a single dlt resource and report the resulting row count."""
    pipeline = dlt.pipeline(
        pipeline_name=f"ted_raw_{table}",
        destination=_postgres_destination(),
        dataset_name=RAW_SCHEMA,
        progress="log",
    )
    pipeline.drop_pending_packages()
    info = pipeline.run(resource)

    with pipeline.sql_client() as client:
        with client.execute_query(f"select count(*) from {RAW_SCHEMA}.{table}") as cursor:
            row_count = int(cursor.fetchone()[0])

    context.log.info("Loaded %s rows into %s.%s", row_count, RAW_SCHEMA, table)
    return MaterializeResult(
        metadata={
            "rows": MetadataValue.int(row_count),
            "dlt_info": MetadataValue.text(str(info)),
        }
    )


@asset(
    key=AssetKey([RAW_SCHEMA, "contract_notices"]),
    group_name="raw_ingestion",
    kinds={"dlt", "postgres"},
)
def contract_notices(context: OpExecutionContext) -> MaterializeResult:
    """TED Contract Notices (calls for tenders)."""
    resource = csv_zip_resource("contract_notices", SOURCES["contract_notices"])()
    return _load(context, resource, "contract_notices")


@asset(
    key=AssetKey([RAW_SCHEMA, "contract_award_notices"]),
    group_name="raw_ingestion",
    kinds={"dlt", "postgres"},
)
def contract_award_notices(context: OpExecutionContext) -> MaterializeResult:
    """TED Contract Award Notices (who won which contract)."""
    resource = csv_zip_resource("contract_award_notices", SOURCES["contract_award_notices"])()
    return _load(context, resource, "contract_award_notices")


@asset(
    key=AssetKey([RAW_SCHEMA, "cpv_codes"]),
    group_name="raw_ingestion",
    kinds={"dlt", "postgres"},
)
def cpv_codes(context: OpExecutionContext) -> MaterializeResult:
    """CPV 2008 reference dictionary."""
    return _load(context, cpv_codes_resource(), "cpv_codes")
