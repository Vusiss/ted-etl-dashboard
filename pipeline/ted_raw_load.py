"""
TED ETL Pipeline — raw layer
Loads CFC, CAN and CPV codes into PostgreSQL schema 'raw' using dlt.

Sources:
  CFC : https://data.europa.eu/api/hub/store/data/ted-contract-notices-2018-2023.zip
  CAN : https://data.europa.eu/api/hub/store/data/ted-contract-award-notices-2018-2023.zip
  CPV : https://ted.europa.eu/documents/d/ted/cpv_2008_xls  (ZIP containing XLSX)
"""

from __future__ import annotations

import csv
import io
import logging
import shutil
import tempfile
import time
import zipfile
from pathlib import Path
from typing import Iterator

import dlt
import pandas as pd
import requests

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s", datefmt="%H:%M:%S")
log = logging.getLogger("ted_pipeline")

CHUNK_SIZE     = 50_000
DOWNLOAD_CHUNK = 8 * 1024 * 1024  # 8 MB

SOURCES = {
    "contract_notices":       "https://data.europa.eu/api/hub/store/data/ted-contract-notices-2018-2023.zip",
    "contract_award_notices": "https://data.europa.eu/api/hub/store/data/ted-contract-award-notices-2018-2023.zip",
    "cpv_codes":              "https://ted.europa.eu/documents/d/ted/cpv_2008_xls",
}


# ── Helpers ────────────────────────────────────────────────────────────────────

def download(url: str, dest: Path, label: str) -> None:
    """Stream-download url to dest, logging progress every ~256 MB."""
    log.info("[%s] Downloading → %s", label, dest)
    resp = requests.get(url, stream=True, timeout=300)
    resp.raise_for_status()

    total, done, last_mb, t0 = int(resp.headers.get("content-length", 0)), 0, 0, time.time()

    with dest.open("wb") as fh:
        for chunk in resp.iter_content(chunk_size=DOWNLOAD_CHUNK):
            if not chunk:
                continue
            fh.write(chunk)
            done += len(chunk)
            mb = done / 1024 / 1024
            if mb - last_mb >= 256:
                elapsed = time.time() - t0
                log.info("[%s] %.0f / %.0f MB  (%.1f MB/s)", label, mb, total / 1024 / 1024, mb / elapsed)
                last_mb = mb

    log.info("[%s] Download complete: %.1f MB in %.1f s", label, done / 1024 / 1024, time.time() - t0)


def iter_csv_from_zip(zip_path: Path, label: str) -> Iterator[list[dict]]:
    """Yield CHUNK_SIZE-row batches from every CSV inside zip_path."""
    with zipfile.ZipFile(zip_path) as zf:
        csv_files = [n for n in zf.namelist() if n.lower().endswith(".csv")]
        log.info("[%s] ZIP contains: %s", label, csv_files)

        for name in csv_files:
            log.info("[%s] Reading %s", label, name)
            with zf.open(name) as raw:
                reader = csv.DictReader(io.TextIOWrapper(raw, encoding="utf-8", errors="replace"))
                chunk, n, total, t = [], 0, 0, time.time()

                for row in reader:
                    chunk.append({k: v or None for k, v in row.items()})
                    if len(chunk) >= CHUNK_SIZE:
                        n += 1; total += len(chunk)
                        log.info("[%s] Chunk %4d — total %9d rows  (%.1f s)", label, n, total, time.time() - t)
                        yield chunk
                        chunk, t = [], time.time()

                if chunk:
                    total += len(chunk)
                    log.info("[%s] Chunk %4d (final) — total %9d rows", label, n + 1, total)
                    yield chunk


# ── dlt resources ──────────────────────────────────────────────────────────────

def csv_zip_resource(name: str, url: str) -> dlt.resource:
    """Factory: returns a dlt resource that downloads a ZIP and streams its CSV."""

    @dlt.resource(name=name, write_disposition="replace")
    def _resource():
        tmpdir = Path(tempfile.mkdtemp(prefix=f"ted_{name}_"))
        try:
            zip_path = tmpdir / f"{name}.zip"
            download(url, zip_path, name)
            yield from iter_csv_from_zip(zip_path, name)
        except zipfile.BadZipFile as exc:
            log.error("[%s] Bad ZIP: %s", name, exc)
            raise
        finally:
            shutil.rmtree(tmpdir, ignore_errors=True)
            log.info("[%s] Temp dir removed", name)

    return _resource


@dlt.resource(name="cpv_codes", write_disposition="replace")
def cpv_codes():
    """Download CPV ZIP, parse both XLSX sheets, yield records."""
    resp = requests.get(SOURCES["cpv_codes"], timeout=120)
    resp.raise_for_status()
    log.info("[cpv_codes] Downloaded %.0f KB", len(resp.content) / 1024)

    with zipfile.ZipFile(io.BytesIO(resp.content)) as zf:
        for xlsx_name in (n for n in zf.namelist() if n.lower().endswith((".xlsx", ".xls"))):
            xl = pd.ExcelFile(io.BytesIO(zf.open(xlsx_name).read()), engine="openpyxl")
            for sheet in xl.sheet_names:
                df = xl.parse(sheet)
                df.columns = [str(c).strip().lower().replace(" ", "_") for c in df.columns]
                df["source_sheet"] = sheet
                records = df.where(pd.notna(df), None).to_dict(orient="records")
                log.info("[cpv_codes] Sheet '%s': %d rows", sheet, len(records))
                yield records


# ── Pipeline ───────────────────────────────────────────────────────────────────

def main():
    log.info("=" * 60)
    log.info("TED RAW PIPELINE — START")
    log.info("=" * 60)

    pipeline = dlt.pipeline(pipeline_name="ted_raw", destination="postgres", dataset_name="raw")

    resources = [
        (csv_zip_resource("contract_notices",       SOURCES["contract_notices"])(),       "contract_notices"),
        (csv_zip_resource("contract_award_notices", SOURCES["contract_award_notices"])(),  "contract_award_notices"),
        (cpv_codes(),                                                                       "cpv_codes"),
    ]

    t_total = time.time()
    for resource, label in resources:
        log.info("\n%s\n  LOADING: %s\n%s", "━" * 60, label, "━" * 60)
        t0 = time.time()
        info = pipeline.run(resource)
        log.info("[%s] Finished in %.1f s (%.1f min)\n%s", label, time.time() - t0, (time.time() - t0) / 60, info)

    log.info("=" * 60)
    log.info("ALL DONE in %.1f s (%.1f min)", time.time() - t_total, (time.time() - t_total) / 60)
    log.info("=" * 60)


if __name__ == "__main__":
    main()
