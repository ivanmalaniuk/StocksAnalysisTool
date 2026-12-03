# 7 - Repository housekeeping, docs, and artifacts

## Objective

Clean repository hygiene, document the current state, and make local setup reproducible without changing application behavior.

## Scope

- Ignore Python caches, SQLite databases, and local environment files.
- Stop tracking generated artifacts: `data/sqlite/stocks.db` and the non-SQLite `data/processed/stocks.db`.
- Commit project context in `AGENTS.md`.
- Rewrite `README.md` for humans.
- Create the local-only `explicacion-proyecto.md` and exclude it through `.git/info/exclude`.
- Update `setup.R` to install the R packages actually used.
- Update `tests/README.md` to describe the current Python test suite.

## Tasks

- [x] Update `.gitignore`.
- [x] Untrack generated artifacts and remove the fake processed DB.
- [x] Rewrite `README.md`.
- [x] Rewrite `AGENTS.md`.
- [x] Create `explicacion-proyecto.md` and exclude it locally.
- [x] Update `setup.R` and `tests/README.md`.
- [x] Verify `pytest`, tracked files, and ignored paths.
- [ ] Commit the work unit and open the PR.

## Acceptance criteria

- `git ls-files` does not list `.pyc`, `*.db`, or `explicacion-proyecto.md`.
- `git check-ignore -v data/sqlite/stocks.db` returns a rule.
- `explicacion-proyecto.md` exists locally and is not tracked.
- `python -m pytest tests/ -q` passes.
- README and AGENTS describe the real current architecture and commands.

## Verification

- `git ls-files`
- `git status --short`
- `git check-ignore -v data/sqlite/stocks.db`
- `python -m pytest tests/ -q`
- Manual review of docs

## Decisions

- Canonical local database stays at `data/sqlite/stocks.db`, but it is no longer committed.
- Temporary web databases will be per session in a later issue.
- `tidyquant` is removed from setup because nothing uses it.
- `testthat` is added to setup for the upcoming R tests.
