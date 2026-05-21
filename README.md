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
