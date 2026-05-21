#!/usr/bin/env bash
# Usage: ./init.sh [--skip-pipeline]
set -euo pipefail

SKIP_PIPELINE=false
[[ "${1:-}" == "--skip-pipeline" ]] && SKIP_PIPELINE=true

step() { echo -e "\n\033[1m▶ $*\033[0m"; }
ok()   { echo -e "  \033[32m✓\033[0m $*"; }
die()  { echo -e "  \033[31m✗ $*\033[0m" >&2; exit 1; }

step "Check requirements"
command -v docker  &>/dev/null || die "docker not found"
command -v python3 &>/dev/null || die "python3 not found"
docker compose version &>/dev/null  || die "docker compose not found"
ok "docker, python3, docker compose"

step "Environment (.env)"
if [[ ! -f .env ]]; then
    cp .env.example .env
    PASS=$(openssl rand -base64 12 | tr -dc 'a-zA-Z0-9' | head -c 16)
    sed -i "s/change_me/$PASS/" .env
    ok ".env created with a random password"
else
    ok ".env already exists — skipping"
fi
set -a; source .env; set +a

step "Python venv + dependencies"
[[ -f .venv/bin/python3 ]] || python3 -m venv .venv
.venv/bin/pip install --quiet --upgrade pip
.venv/bin/pip install --quiet -r requirements.txt
ok "venv ready"

step "dlt config"
mkdir -p .dlt
cat > .dlt/config.toml <<TOML
[runtime]
log_level = "INFO"

[destination.postgres]
dataset_name = "raw"
TOML
cat > .dlt/secrets.toml <<TOML
[destination.postgres.credentials]
database = "${POSTGRES_DB}"
username = "${POSTGRES_USER}"
password = "${POSTGRES_PASSWORD}"
host     = "${POSTGRES_HOST}"
port     = ${POSTGRES_PORT}
TOML
ok ".dlt/config.toml and secrets.toml written"

step "PostgreSQL (Docker)"
docker compose up -d
until [[ "$(docker inspect -f '{{.State.Health.Status}}' ted_postgres 2>/dev/null)" == "healthy" ]]; do
    printf '.'; sleep 3
done
echo
ok "ted_postgres is healthy"

DATA_LOADED=$(docker exec ted_postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc \
    "SELECT COUNT(*) FROM information_schema.tables
     WHERE table_schema='raw' AND table_name='contract_notices';" 2>/dev/null || echo 0)

if [[ "$SKIP_PIPELINE" == true ]]; then
    echo -e "\n  \033[33m⚠ Skipping pipeline (--skip-pipeline)\033[0m"
elif [[ "$DATA_LOADED" == "1" ]]; then
    ok "Data already loaded — skipping pipeline"
else
    step "dlt pipeline (~30 min)"
    mkdir -p local
    .venv/bin/python3 pipeline/ted_raw_load.py 2>&1 | tee local/pipeline_run.log
    ok "Pipeline done — logs: local/pipeline_run.log"
fi

step "Row counts"
docker exec ted_postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "
    SELECT 'contract_notices'       AS table_name, COUNT(*) AS rows FROM raw.contract_notices
    UNION ALL
    SELECT 'contract_award_notices',               COUNT(*)         FROM raw.contract_award_notices
    UNION ALL
    SELECT 'cpv_codes',                            COUNT(*)         FROM raw.cpv_codes;" 2>/dev/null \
    || ok "Tables not yet populated"

echo -e "\n\033[1m\033[32m✓ Done.\033[0m  DB: postgresql://${POSTGRES_USER}:***@${POSTGRES_HOST}:${POSTGRES_PORT}/${POSTGRES_DB}\n"
