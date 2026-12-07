# 8 - Ingestion CLI and test hardening

## Objective

Expose CSV ingestion as a robust CLI for Shiny/system2, and harden parsing/insertion with tests.

## Scope

- `scripts/ingest.py` argparse CLI: `--csv` `--db` `--symbol` required, `--name` optional.
- `scripts/ingestion/__init__.py`; remove `sys.path` hack from tests.
- Refactor `load_csv.py`: no side effects on import; accept symbol/name; separate parse/insert.
- Error handling: missing CSV, missing columns, invalid row, unwritable DB; nonzero exit + clear message.
- Idempotent re-ingest by `(stock_id, date)` (INSERT OR IGNORE/upsert).
- Add `requirements-dev.txt` (pytest); doc install.
- Tests: cleaners, errors, duplicate date, idempotent reingest, CLI args/invalid paths/temp DB.

## Tasks

- [x] Create task doc/mirror.
- [x] Add failing tests for CLI/errors/idempotency (RED).
- [x] Implement refactor + CLI + idempotency/errors (GREEN).
- [x] Update docs/requirements-dev and verify.
- [ ] Commit and open PR.

## Acceptance criteria

- `python scripts/ingest.py --csv <csv> --db /tmp/test.db --symbol MELI` loads 124 rows.
- Reingest keeps 124 rows.
- Invalid CSV exits nonzero and leaves no half-written DB.
- `pytest` passes.

## Verification

- `python -m pytest tests/ -q` -> `14 passed in 2.73s`
- `python scripts/ingest.py --csv "data/original_files/MercadoLibre Stock Price History.csv" --db /tmp/test_meli.db --symbol MELI --name MercadoLibre` -> `124 filas insertadas`
- Reingesta mismo comando -> `0 filas insertadas`; conteo DB = 124

## Progress / Evidence

- RED: tests nuevos fallaron (sin CLI/Path import y falta de contrato nuevo en load_csv_to_db).
- GREEN: refactor de `load_csv.py`, nuevo `scripts/ingest.py`, `__init__.py`, idempotencia `INSERT OR IGNORE`, validaciones y docs.


## Decisions

- Idempotency: `INSERT OR IGNORE` on `stock_prices(stock_id,date)` via SQLite conflict target.
- `load_csv_to_db` returns inserted row count; CLI prints concise summary.
- Validate required columns and fail with clear `ValueError`/`SystemExit`.
