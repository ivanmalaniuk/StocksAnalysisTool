# AGENTS.md — Project Context for AI Assistants

> Read this file first. It is the memory between sessions.

---

## Project

**StocksAnalysisTool** is a quantitative financial analysis project by a 3rd-year Systems Engineering student.

It ingests historical stock price CSVs from Investing.com, stores them in SQLite, computes financial statistics in R, and displays them in a Shiny dashboard. The final goal is a web app where anyone can upload a CSV and get an analysis.

---

## Current status

| Component | Status |
|-----------|--------|
| Python ingestion CLI (`scripts/ingest.py`) | Implemented in branch (issue #8) |
| Python ingestion module (`scripts/ingestion/load_csv.py`) | Refactored: no side effects, validation, idempotent insert |
| Python tests (`tests/test_load_csv.py`) | Passing locally: 14 tests |
| R data layer and returns (`R/db.R`, `R/returns.R`) | Merged (PR #14, issue #2) |
| R tests (`tests/testthat/`) | Passing locally: 231 PASS (`Rscript tests/testthat.R`) |
| R basic statistics (`R/metrics.R`, tests, `docs/formulas.md`) | Merged (PR #16, issue #3) |
| R advanced statistics: covariance, Beta, Pearson | Merged (PR #17, issue #9) |
| R plots (`R/plots.R`, tests) | Merged (PR #18, issue #4) |
| R app helpers (`R/app_helpers.R`, tests) | Merged (PR #19, issue #5) |
| Shiny local app | Merged (PR #19, issue #5) |
| CSV upload with per-session SQLite | Merged (PRs #20, #21; issue #10) |
| Docker and deploy | Commits merged into `feat/10-csv-upload` (PR #22), but not in `main`; recovery PR #23 open (issue #11) |
| CI | Pending (issue #12) |

Current work unit: **PR #23, recovery of #11 into `main`** (branch `feat/11-docker-deploy`).
Next suggested issue: **#12 CI**.

> Delivery incident: PR #22 merged into `feat/10-csv-upload` 11 seconds after PR #21 merged that
> branch into `main`, so the Docker commits never reached `main`. `main` has no `Dockerfile`,
> `render.yaml` or `.dockerignore` yet. The recovery PR from `feat/11-docker-deploy` to `main`
> fixes that. Verify with `git ls-tree --name-only origin/main` before assuming Docker is on `main`.

---

## The Golden Rule

```text
Python writes SQLite. R reads SQLite. They never call each other.
```

The database is the only shared dependency. Python and R stay independently testable.

---

## Target architecture

```text
Python CLI (CSV in, SQLite out)
        ↓
data/sqlite/stocks.db (local mode)
        ↓
R/ pure functions (db.R, returns.R, metrics.R, plots.R)
        ↓
Shiny app (app/)
```

For web uploads, each session uses a temporary SQLite database. The shared local database is only for local mode.

No extra frameworks, layers, or dependencies without a justifying issue.

---

## Current structure

```text
StocksAnalysisTool/
├── app/                         # Shiny: global.R (carga), ui.R, server.R
├── data/
│   ├── original_files/          # Raw Investing.com CSVs (tracked)
│   ├── processed/               # Future exports
│   └── sqlite/                  # Local stocks.db (ignored, not committed)
├── docs/formulas.md             # Metric formulas and conventions
├── Dockerfile                   # R + Python image (issue #11)
├── .dockerignore                # Build context without data/ or secrets
├── render.yaml                  # Render blueprint (Docker, free plan)
├── odd/tasks/                   # ODD work documents per issue
├── scripts/
│   ├── ingest.py                # CLI: CSV → SQLite
│   └── ingestion/               # Python CSV → SQLite module
├── tests/                       # Python tests + testthat/ (R tests)
├── R/                           # R pure functions (db, returns, metrics, plots, app_helpers, upload_helpers)
├── setup.R                      # R package installer
├── requirements.txt             # Python dependencies
├── requirements-dev.txt         # Python dev dependencies (pytest)
├── README.md
└── AGENTS.md
```

---

## Data flow

```text
CSV (Investing.com)
        ↓
scripts/ingestion/load_csv.py   (pandas: prices, volume K/M, percentages, dates)
        ↓
data/sqlite/stocks.db           (stocks + stock_prices, unique stock_id + date)
        ↓
R/db.R                          (read symbols and prices)
        ↓
R/returns.R                     (simple returns by default)
        ↓
R/metrics.R                     (mean, median, variance, sd, CV, covariance, Beta, kurtosis)
        ↓
R/plots.R                       (ggplot2)
        ↓
app/                            (Shiny)
```

---

## Workflow conventions

1. Issues first. Before code, create or update the issue with context, acceptance criteria, and expected tests. Show the issue list and wait for approval before implementing.
2. One issue = one branch (`feat/<n>-slug`, `fix/<n>-slug`, `chore/<n>-slug`) = one PR. Never commit to `main`.
3. TDD: failing test first (red commit), minimal implementation (green commit), then refactor. If a behavior has no runnable test, state the exception and run proportional checks.
4. Open the PR with `gh pr create`. The body includes `Closes #<n>`, what changed, why, how to test, and decisions. Explain it in chat too.
5. The human reviews and merges. The agent never merges.
6. Conventional Commits in English: `feat:`, `fix:`, `test:`, `docs:`, `chore:`.
7. Update `AGENTS.md` and the local `explicacion-proyecto.md` at the end of each session/PR.

---

## Language and comments

- Reply to the user in Spanish.
- Code and identifiers in English.
- Issues, PRs, `explicacion-proyecto.md`, and R comments in Spanish.
- Every code file starts with a short comment explaining what it does.
- R files need extensive Spanish comments: what each block does, which R function or package is used and why, language concepts (vectors, data frames, NA, etc.), and the financial formula behind the code.
- Generated technical artifacts default to English unless the user asks otherwise.
- Do not add AI attribution or `Co-Authored-By` to commits.

---

## Documentation

- `README.md`: human-facing project docs.
- `AGENTS.md`: agent-facing context and session memory.
- `explicacion-proyecto.md`: local-only study guide. It lives in the repo root but is excluded through `.git/info/exclude`, never `.gitignore`. Verify it is not tracked.
- `odd/tasks/<feature>.md`: ODD work document per issue, mirrored to Engram under `odd/<feature>/tasks`.

---

## Formulas / metrics contract

- Metrics formulas and conventions are documented in `docs/formulas.md`.
- Issue #3 return metrics output contract (Spanish keys): `media, moda, varianza, desviacion_estandar, asimetria, curtosis, exceso_curtosis, tipo_curtosis` plus `metrics_labels()` table (`nombre`, `etiqueta`).
- Issue #9 pair metrics (sample, N-1): `covariance_returns(x,y)`, `pearson_correlation(x,y)`, `beta(stock_returns, benchmark_returns)`. `aligned_returns(con, stock_symbol, benchmark_symbol)` returns date-aligned closes (inner join, no fill).

---

## Shiny app (issue #5)

- `app/global.R` sources `R/*.R` and defines `DB_PATH` (local mode).
- `app/server.R` reads through `load_symbols(path)` and `load_prices(symbol, path)` from `R/app_helpers.R`; helpers have no Shiny dependency, so they are unit tested.
- Benchmark metrics reuse the selected date range (`filter_aligned_returns`).
- Empty DB, missing schema, or unknown symbol show a UI message instead of crashing.

### CSV upload (issue #10)

- `R/upload_helpers.R` validates the CSV (extension, size ≤ 10 MB, required columns, rows) and runs `scripts/ingest.py` with `system2()` (no shell).
- Each upload creates a session SQLite via `tempfile()`; `data/sqlite/stocks.db` is never written by the web flow.
- `session$onSessionEnded` deletes the session database; switching back to local mode deletes it too.
- `STOCKS_ANALYSIS_PYTHON` overrides the Python interpreter used by the CLI call.

## Commands

Python tests:

```bash
python -m pytest tests/ -q
```

Python ingestion (current module):

```bash
python scripts/ingestion/load_csv.py
```

Python ingestion CLI (issue #8):

```bash
python scripts/ingest.py --csv "data/original_files/MercadoLibre Stock Price History.csv" \
  --db data/sqlite/stocks.db --symbol MELI
```

R package setup:

```bash
Rscript setup.R
```

R tests (after issue #2):

```bash
Rscript tests/testthat.R
```

Shiny app:

```bash
Rscript -e "shiny::runApp('app')"
```

Docker (issue #11):

```bash
docker build -t stocks-analysis .
docker run -p 3838:3838 stocks-analysis
curl -fsS http://localhost:3838/
docker run --rm stocks-analysis Rscript tests/testthat.R
```

---

## Database

Canonical local database: `data/sqlite/stocks.db`. It is generated, ignored, and never committed.

Tables:

- `stocks(id, symbol, name, created_at)`.
- `stock_prices(id, stock_id, date, close, open, high, low, volume, change_pct, created_at)` with `UNIQUE(stock_id, date)`.

`data/processed/stocks.db` was a text file, not a database, and was removed in #7.

---

## Financial definitions

Document these in code, tests, and issues:

- Returns: simple returns by default: `R_t = P_t / P_{t-1} - 1`.
- Variance and standard deviation: sample estimators (`n - 1`).
- Covariance: sample estimator (`n - 1`).
- Beta: `cov(stock, benchmark) / var(benchmark)`.
- Kurtosis: excess kurtosis (Fisher, normal = 0). Use the sample estimator equivalent to Excel `KURT` and document the formula.
- Benchmark: another symbol in `stocks` / `stock_prices`; align series by date.
- Sharpe ratio: future, not in the current roadmap.

Tests for Beta, variance, and kurtosis must use hand-calculated values and state the definition used.

---

## Architecture decisions

- Single local SQLite database at `data/sqlite/stocks.db`; no committed DB.
- Web mode uses a per-session temporary SQLite database.
- R functions are pure and live in `R/`; they replace `src/analysis/`.
- R tests use `testthat` in `tests/testthat/` with a `tests/testthat.R` runner.
- Shiny is the only UI. No separate API or frontend.
- Python remains a CLI invoked by Shiny with `system2()`.
- Benchmark is a symbol, not a new table.
- Deploy: single Docker image with R + Python; Render (Docker, free plan) is the first target.
- The image reads `PORT`, `DB_PATH` and `STOCKS_ANALYSIS_PYTHON` from the environment; Render injects `PORT`.
- `DB_PATH` defaults to `/app/data/sqlite/stocks.db` locally and `/tmp/stocks.db` on Render (ephemeral filesystem).
- CI runs `pytest` and `testthat`; no deploy in CI.
- Avoid unnecessary dependencies. `tidyquant` was removed because nothing used it.

---

## Issue roadmap

1. #7 Housekeeping: gitignore, docs, artifacts.
2. #8 Ingestion CLI and test hardening.
3. #2 R data layer and returns.
4. #3 Basic return statistics.
5. #9 Covariance, Beta, and kurtosis with benchmark.
6. #4 Plots with ggplot2.
7. #5 Local Shiny MVP.
8. #10 CSV upload with per-session SQLite.
9. #11 Docker and deploy.
10. #12 CI.

---

## Known blockers

- The active `gh` account (`ivanmalaniuk`) lacks the `workflow` scope. Before pushing `.github/workflows/`, run `gh auth refresh -s workflow` or switch to `ivann-02`.
- R packages `shiny`, `ggplot2`, `testthat`, `DBI` and `RSQLite` must be installed; `Rscript setup.R` installs the declared ones.
- The Shiny app needs a populated local DB or an uploaded CSV. With an empty local DB it shows a message; ingest first:
  `python scripts/ingest.py --csv "data/original_files/MercadoLibre Stock Price History.csv" --db data/sqlite/stocks.db --symbol MELI`.
- Native review of PRs is blocked while the `review-*` agents' model `opencode/glm-5.3-flash-free` stays unavailable; PR #19's review transaction is frozen (lineage `review-a4c800f0cfc6a87d`).

---

## Session close checklist

- [ ] `python -m pytest tests/ -q` passes.
- [ ] R tests pass if the R layer exists.
- [ ] `AGENTS.md` reflects current status, issues, next issue, commands, and decisions.
- [ ] `explicacion-proyecto.md` is updated and still untracked.
- [ ] No generated artifacts are tracked.
- [ ] PR is open with `Closes #<n>` and a clear body.
