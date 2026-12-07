# 2 - R data layer and returns

## Objective

Add a pure R data-access/returns layer over SQLite with `testthat` coverage, replacing broken legacy R stubs.

## Scope

- `R/db.R`: `connect_db(path)`, `disconnect_db(con)`, `list_symbols(con)`, `get_prices(con, symbol)`.
- `R/returns.R`: `simple_returns(prices)`; `log_returns(prices)` optional and documented.
- `tests/testthat.R` runner + `tests/testthat/` tests using a temporary SQLite DB.
- Remove stale files: `src/analysis/test_connections.R`, `scripts/calculations.R`, `scripts/db_managment.R`.
- Spanish comments in R code; formulas documented.

## Tasks

- [x] Create ODD task doc and Engram mirror.
- [x] Add failing `testthat` tests for returns and DB layer (RED).
- [x] Implement `R/db.R` and `R/returns.R` (GREEN).
- [x] Remove stale R scripts/stub and refactor minimally.
- [x] Run R tests + pytest; record evidence.
- [x] Update docs/AGENTS and commit/open PR.

## Acceptance criteria

- `Rscript tests/testthat.R` passes.
- `simple_returns` returns length `n-1`, orders by date, no leading NA.
- `get_prices` uses parameterized query and returns only requested symbol.
- Missing symbol returns empty data.frame (documented, controlled).
- <2 prices returns empty numeric vector / controlled result per tests.
- Tests use temp/in-memory DB; no writes to `data/sqlite/stocks.db`.

## Verification

- `Rscript tests/testthat.R` -> `[ FAIL 0 | WARN 0 | SKIP 0 | PASS 22 ]`
- `python -m pytest tests/ -q` -> `6 passed in 0.64s`

## Decisions

- Missing symbol: return empty data.frame with `date`,`close` columns (controlled, no crash).
- `simple_returns`: accepts numeric vector or data.frame with `close`; sorts by date when date provided.
- `log_returns`: included as small documented pure function.

## Progress / Evidence

- Started: 2026-12-06. Branch `feat/2-r-data-layer-returns`.
- RED: `Rscript tests/testthat.R` failed because `R/db.R` and `R/returns.R` were missing.
- GREEN: implemented `R/db.R` and `R/returns.R`; removed `src/analysis/test_connections.R`, `scripts/calculations.R`, `scripts/db_managment.R`.
- Verification: `Rscript tests/testthat.R` PASS 22; `python -m pytest tests/ -q` PASS 6.
