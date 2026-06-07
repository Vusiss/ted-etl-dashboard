# TED ETL Dashboard — Raw Layer

dlt pipeline that loads TED (Tenders Electronic Daily) procurement data into a `raw` schema in PostgreSQL.

## Data sources

| Resource | URL | Size |
|---|---|---|
| Contract Notices (CFC) | `data.europa.eu/.../ted-contract-notices-2018-2023.zip` | ~235 MB ZIP / ~3.7 GB CSV |
| Contract Award Notices (CAN) | `data.europa.eu/.../ted-contract-award-notices-2018-2023.zip` | ~560 MB ZIP / ~4.0 GB CSV |
| CPV Codes | `ted.europa.eu/documents/d/ted/cpv_2008_xls` | ~3.5 MB ZIP / ~4.5 MB XLSX |

## Quick start

**Requirements:** Docker, Docker Compose, Python ≥ 3.10

```bash
git clone <repo> && cd ted-etl-dashboard
chmod +x init.sh
./init.sh
```

That's it. `init.sh` handles everything:

1. Creates `.env` with a random password (from `.env.example`)
2. Creates a Python venv and installs dependencies
3. Writes `.dlt/config.toml` and `.dlt/secrets.toml`
4. Starts PostgreSQL 16 in Docker and waits for healthy status
5. Runs the dlt pipeline (~30 min) and prints row counts when done

To set up the environment without loading data:

```bash
./init.sh --skip-pipeline
```

To re-run only the pipeline later:

```bash
.venv/bin/python3 pipeline/ted_raw_load.py
```

## Project structure

```
├── init.sh                  # one-command setup
├── docker-compose.yml       # PostgreSQL 16
├── .env                     # credentials (gitignored)
├── .env.example             # template
├── requirements.txt
├── .dlt/
│   ├── config.toml          # pipeline & dataset config
│   └── secrets.toml         # DB credentials (gitignored)
└── pipeline/
    └── ted_raw_load.py      # dlt pipeline
```

## Results (schema `raw`)

| Table | Rows |
|---|---|
| `raw.contract_notices` | 7 716 823 |
| `raw.contract_award_notices` | 6 198 063 |
| `raw.cpv_codes` | 10 357 |

---

# Warehouse layer (dbt)

On top of the `raw` schema, a dbt project (`dbt/`) builds a Kimball **star schema**.
Source data is cleansed in a `staging` schema (views) and modelled into a `marts`
schema (tables): one fact surrounded by five conformed dimensions.

```
                         dim_date
                            │
        dim_buyer ──────────┼────────── dim_product
                            │
                  fact_contract_award
                            │
      dim_supplier ─────────┴────────── dim_location
```

## Running

The dbt profile lives in `dbt/profiles.yml`, so always pass `--profiles-dir .`
from the `dbt/` directory. Credentials are read from `.env`.

```bash
source .venv/bin/activate && set -a && source .env && set +a
cd dbt
dbt run  --profiles-dir .     # build staging views + marts tables
dbt test --profiles-dir .     # run schema tests
dbt compile --profiles-dir .  # render SQL without touching the database
```

## Layers & models

**Staging** (`staging` schema, materialised as views) — one model per source,
trimmed and type-cast, no business logic:

| Model | Purpose |
|---|---|
| `stg_contract_award_notices` | Cleansed CAN: dates → DATE, money → NUMERIC, derives `days_to_award`. |
| `stg_contract_notices` | Cleansed CN (calls for tenders); exposes `future_can_id` for CN→CAN linkage. |
| `stg_cpv_codes` | Cleansed CPV dictionary (keeps valid 8-digit-check codes). |

**Marts** (`marts` schema, materialised as tables):

| Model | Grain | Notes |
|---|---|---|
| `dim_date` | one day | Calendar 2014–2024 + sentinel `19000101` for missing dates. |
| `dim_buyer` | buyer × country | `cae_name` unnested on `;`/`---`, names normalised & deduplicated. |
| `dim_supplier` | supplier × country | `win_name` unnested in parallel with `win_country_code`. |
| `dim_product` | CPV code | Full CPV hierarchy (division→group→class→category) with level names. |
| `dim_location` | NUTS code | Garbage NUTS filtered; most frequent town/postal attached via `mode()`. |
| `fact_contract_award` | award × buyer | Awards only; values split equally across buyers (`buyer_count`). |

## Macros

Models stay declarative by delegating repeated SQL to small, named macros
(`dbt/macros/`). Reusable helpers:

| Macro | What it returns |
|---|---|
| `clean_text(column, default=None)` | `trim`; empty → NULL, or `default` when given. |
| `yes_no(column)` | TED `Y`/`N` flag → `'Yes'` / `'No'` / `'Unknown'`. |
| `split_first(column, delimiter='---')` | First trimmed token of a multi-valued field. |
| `parse_ted_date(column)` | `'DD/MM/YY'` string → DATE (blank → NULL). |
| `parse_money(column)` | String → `NUMERIC(20,4)`; non-positive → NULL. |
| `multivalue_array(column, default)` | Split `;`/`---` into an array for `LATERAL UNNEST`. |
| `normalize_entity_name(column)` | Unify dashes/whitespace + Initial Caps, so spelling variants of a name deduplicate. |
| `cpv_level_name(prefix_len)` | CTE body resolving the English name of a CPV level (2/3/4/5 digits). |

Lookup/decoding macros (raw code → readable label):

| Macro | Maps |
|---|---|
| `map_buyer_type(column)` | `cae_type` code → authority type. |
| `map_main_activity(column)` | Activity text → tidy label (`'Multiple Activities'` when comma-packed). |
| `map_country_name(column)` | ISO country code → country name. |
| `map_procedure_type(column)` | `top_type` → procedure name. |
| `map_contract_type(column)` | `W`/`U`/`S` → Works/Supplies/Services. |
| `map_award_criteria(column)` | `M`/`V`/`L` → award-criteria label. |

`generate_schema_name` overrides dbt's default so custom schemas (`staging`,
`marts`) are used verbatim instead of being prefixed with the target schema.

## Modelling decisions worth knowing

- **Multi-buyer awards.** Some awards list several authorities in `cae_name`.
  Each becomes its own fact row and monetary values are divided by `buyer_count`,
  so value sums stay correct. For counts use `count(distinct id_award)` /
  `count(distinct id_notice_can)`, **never `count(*)`**.
- **Counting notices.** There is no separate notices fact. Questions about
  "calls for tenders that came to fruition" are answered from
  `fact_contract_award` via `count(distinct id_notice_can)` — every grouping
  attribute (contract type, framework flag, CPV category, country) is constant
  within a notice.
- **First-value joins.** The fact joins the *first* CPV / winner / NUTS of each
  award (additional values are not modelled).
- **`days_to_award`** measures award-notice dispatch → award and is populated for
  only ~6% of rows; treat it as indicative.
- **Name dedup is lossy by design.** `normalize_entity_name` Initial-Caps names
  so `"ACME  Ltd"`, `"acme ltd"` and `"Acme—Ltd"` collapse to one entity.

---

# Orchestration (Dagster)

The whole pipeline — dlt ingestion **and** the dbt warehouse — is orchestrated as
a single Dagster asset graph (`orchestration/`). Raw ingestion assets are wired
as the upstream dependencies of the dbt sources, so Dagster understands the full
lineage and you can materialise any slice of it.

```
[raw/contract_notices]        ┐
[raw/contract_award_notices]  ├─(dlt)→ raw schema ─→ stg_* (views) ─→ dim_* / fact_* (tables)
[raw/cpv_codes]               ┘                              (dbt build = run + test)
```

| File | Role |
|---|---|
| `orchestration/raw_assets.py` | Three `@asset`s (one per source) running the dlt resources from `pipeline/ted_raw_load.py`; keyed `["raw", <table>]`. |
| `orchestration/dbt_assets.py` | `@dbt_assets` over the dbt manifest; `dbt build` runs models + tests. A translator maps dbt sources to the raw asset keys. |
| `orchestration/__init__.py` | `Definitions`: assets, the `dbt` resource, two jobs and a (stopped) weekly schedule. |
| `pyproject.toml` | `[tool.dagster]` entry so `dagster dev` finds the code location. |

## Install

Dagster is not in `requirements.txt` (it has its own dependency tree). Install it
into the project venv:

```bash
source .venv/bin/activate
pip install "dagster>=1.9" dagster-webserver dagster-dbt
```

## Run

Both dlt and dbt read the same `POSTGRES_*` variables, so export `.env` first and
launch from the repo root:

```bash
set -a && source .env && set +a
dagster dev
```

Open http://localhost:3000. In the UI you can:

- **Materialise all** — runs the full graph (re-downloads ~800 MB, ~30 min, then
  rebuilds and tests the warehouse).
- **Materialise only the dbt assets** — rebuilds + tests the marts without
  re-ingesting (the common inner-loop action).

## Jobs & schedule

| Name | Selection |
|---|---|
| `ted_full_refresh` | Everything: re-ingest raw → `dbt build`. |
| `ted_dbt_build` | dbt models + tests only. |
| `weekly_full_refresh` | `ted_full_refresh` every Monday 03:00 (created **stopped**; enable it in the UI). |
