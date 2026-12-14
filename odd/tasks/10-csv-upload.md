# Feature: Subida de CSV con SQLite temporal por sesión (Issue #10)

## Objetivo
Que un usuario suba un CSV de Investing.com desde la app Shiny y vea el análisis,
sin tocar `data/sqlite/stocks.db`: cada sesión usa una SQLite temporal propia.

## Problema / Por qué
El modo local asume una DB compartida. El objetivo final es web: cualquiera sube su CSV.
Se necesita validación, ingestión con el CLI de Python ya existente (#8) y limpieza al cerrar.

## Alcance
- `R/upload_helpers.R`: `clean_symbol()`, `validate_upload_csv()`, `new_session_db()`,
  `cleanup_session_db()`, `find_python()`, `ingest_csv()`.
- `app/ui.R`: selector de fuente (local/upload), `fileInput`, símbolo, botón de carga.
- `app/server.R`: DB activa (local o temporal), handler de subida, errores de Python,
  limpieza con `session$onSessionEnded`.
- `app/global.R`: `APP_ROOT` e `INGEST_SCRIPT` para invocar `scripts/ingest.py`.
- Tests: validación, creación/limpieza, integración real con el CLI, errores y aislamiento de la DB local.

Fuera de alcance: auth, persistencia, DB multiusuario, storage en la nube (#11).

## Restricciones
- `system2()` con argumentos vectoriales, sin shell.
- El flujo web nunca escribe en `data/sqlite/stocks.db`.
- Límite de subida: 10 MB (`MAX_CSV_BYTES`).
- Columnas mínimas: `Date, Price, Open, High, Low, Vol., Change %` (las mismas del CLI).

## Checklist
- [x] S1: Tests rojos de validación, DB temporal, integración con el CLI y errores.
      Ruta: delegated (routing: direct inline; 11 tests en `tests/testthat/test_upload_helpers.R`).
- [x] S2: Implementar `R/upload_helpers.R` + UI/server (`app/global.R`, `app/ui.R`, `app/server.R`).
      Ruta: delegated (routing: direct inline; 4 archivos no triviales, un escritor).
- [x] S3: Verificación (R + pytest + smoke) y docs/estado (`AGENTS.md`, `README.md`).

## Criterios de aceptación
- Subir un CSV válido muestra métricas y gráficos.
- Un CSV inválido muestra un error claro y no rompe la app.
- No se escribe en `data/sqlite/stocks.db` desde el flujo web.
- Al cerrar la sesión no quedan DB temporales.
- `Rscript tests/testthat.R` pasa.

## Checks
- `Rscript tests/testthat.R`
- `python -m pytest tests/ -q`
- `tests/testthat/test_server_upload.R` con `shiny::testServer()`: upload válido, CSV inválido,
  sin archivo, símbolo inválido, vuelta a local, cierre de sesión y aislamiento de la DB local.
- Smoke HTTP: `shiny::runApp('app')`.

## Evidencia
- RED: `Rscript tests/testthat.R` → `[ FAIL 1 | PASS 154 ]` (falta `R/upload_helpers.R`).
- GREEN: `Rscript tests/testthat.R` → `[ FAIL 0 | WARN 0 | SKIP 0 | PASS 230 ]`.
- `python -m pytest tests/ -q` → 14 passed.
- Smoke upload válido: DB temporal creada (distinta de la local), MELI con 4 precios → 3 retornos,
  `media=0.0005397`, mensaje de éxito, métricas y plots disponibles.
- Smoke CSV con columnas faltantes: `alert-danger` "Missing required columns: Open, High, Low, Vol., Change %." y sin DB.
- Smoke sin archivo: "Choose a .csv file first."; símbolo inválido: "Enter a valid symbol...".
- Smoke vuelta a modo local: DB temporal borrada del disco y símbolos leídos de la DB local.
- Integración real con `scripts/ingest.py`: inserta en la DB temporal, no crea datos con CSV inválido,
  devuelve error ante DB imposible y ante un intérprete inexistente.
- Aislamiento: `test_server_upload.R` crea una DB local temporal con el esquema real y verifica
  que tamaño/mtime no cambian tras una subida; no depende de `data/sqlite/stocks.db` (no commiteada).
- Cobertura del server: 7 tests con `testServer` prueban el handler de subida, los errores de
  validación/CLI, la limpieza al volver a local y al cerrar sesión, y el aislamiento de la DB local.
- Smoke HTTP: `shiny::runApp('app')` → HTTP 200, sirve el panel "Upload CSV", sin errores.

## Revisión
- Lente `review-reliability`: 2 CRITICAL (el server reactivo no tenía tests; el aislamiento
  dependía de una DB local no commiteada), 4 WARNING y 1 SUGGESTION.
- CRITICAL 1 y 2 resueltos en `bc9b885` con `tests/testthat/test_server_upload.R`.
- El transporte de revisión de OpenCode rechaza la captura (`provider_failed`) después de que
  la lente completa: pendiente reiniciar la app y retomar el lineage.

## Commits
- 4eee6f5 test: add csv upload and session db tests
- c2a718a feat: add csv upload with per-session sqlite
- 5ae6383 docs: record csv upload status and evidence
- bc9b885 test: cover shiny upload flow and local db isolation
- cb0118b docs: record upload server test coverage

## Próximo paso
PR encadenado sobre #5 (`feat/5-shiny-local-mvp`); luego issue #11 (Docker y deploy).
