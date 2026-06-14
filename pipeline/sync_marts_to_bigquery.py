"""Serving-layer sync: copy the dbt `marts` star schema from GCP Cloud SQL
(Postgres) into BigQuery, so Power BI Service can refresh directly from BigQuery
WITHOUT an on-premises data gateway.

The dbt pipeline still builds marts in Cloud SQL; this is only a thin copy of the
finished tables (no model rewriting). Full `replace` each run — marts are small.

Env vars (loaded from .env):
  GCP_SQL_HOST / GCP_SQL_PORT / GCP_SQL_DB / GCP_SQL_USER / GCP_SQL_PASSWORD
      source Cloud SQL connection (same ones dbt/dlt already use)
  GOOGLE_APPLICATION_CREDENTIALS   path to the BigQuery service-account JSON key
  BQ_DATASET   target BigQuery dataset (default 'ted_marts')
  BQ_LOCATION  dataset region, must match the dataset you created (default 'EU')

Run:
  set -a && source .env && set +a
  export GOOGLE_APPLICATION_CREDENTIALS=/path/to/ted-bq-sa.json
  ./.venv/bin/python -m pipeline.sync_marts_to_bigquery
"""

import os
from urllib.parse import quote_plus

import dlt
from dlt.sources.sql_database import sql_database

# Star schema consumed by Power BI: fact + dimensions. int_cn_lookup is an
# intermediate helper feeding the fact and is intentionally NOT copied.
MARTS_TABLES = [
    "fact_contract_award",
    "dim_date",
    "dim_buyer",
    "dim_supplier",
    "dim_product",
    "dim_location",
]


def _cloud_sql_url() -> str:
    """SQLAlchemy URL for the Cloud SQL marts schema (SSL required)."""
    user = os.environ["GCP_SQL_USER"]
    password = quote_plus(os.environ["GCP_SQL_PASSWORD"])
    host = os.environ["GCP_SQL_HOST"]
    port = os.environ.get("GCP_SQL_PORT", "5432")
    dbname = os.environ["GCP_SQL_DB"]
    return f"postgresql://{user}:{password}@{host}:{port}/{dbname}?sslmode=require"


def main():
    source = sql_database(
        credentials=_cloud_sql_url(),
        schema="marts",
        table_names=MARTS_TABLES,
        backend="pyarrow",  # batch via Arrow — far faster than row-by-row for the 3.5M-row fact
    )

    pipeline = dlt.pipeline(
        pipeline_name="marts_to_bigquery",
        destination=dlt.destinations.bigquery(
            location=os.environ.get("BQ_LOCATION", "EU"),
        ),
        dataset_name=os.environ.get("BQ_DATASET", "ted_marts"),
        progress="log",
    )

    info = pipeline.run(source, write_disposition="replace")
    print(info)
    return info


if __name__ == "__main__":
    main()
