#!/usr/bin/env bash
# Uruchamia Dagstera (dagster dev) na NixOS.
#
# Dlaczego ten wrapper: numpy/pandas instalowane jako pip-wheele (manylinux)
# ładują przez dlopen libstdc++/libz/libzstd, których NixOS nie wystawia w
# standardowych ścieżkach — bez tego code location się nie ładuje. Wskazujemy te
# konkretne biblioteki z zestawu nix-ld, ale NIE dokładamy glibc z nix-ld (jest
# nowszy niż glibc Pythona i miesza się do segfaulta), więc bierzemy tylko
# gcc-lib + zlib + zstd. Ścieżki czytamy dynamicznie z symlinków nix-ld, więc
# przeżywają aktualizacje systemu.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NIXLD=/run/current-system/sw/share/nix-ld/lib

set -a
# shellcheck disable=SC1091
source "$ROOT/.env"
set +a

export LD_LIBRARY_PATH="$(dirname "$(readlink -f "$NIXLD/libstdc++.so.6")"):$(dirname "$(readlink -f "$NIXLD/libz.so.1")"):$(dirname "$(readlink -f "$NIXLD/libzstd.so.1")")${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

echo "Dagster -> DBT_TARGET=${DBT_TARGET:-dev} (cloud = GCP Cloud SQL, dev = lokalny Docker)"
exec "$ROOT/.venv/bin/dagster" dev "$@"
