# Feature: App Shiny local MVP (Issue #5)

## Objetivo
App Shiny local que lee `data/sqlite/stocks.db` y muestra métricas/gráficos por símbolo.

## Problema / Por qué
`app/ui.R` y `app/server.R` estaban vacíos. Es el primer paso del objetivo final (app web):
validar en local el flujo DB → retornos → métricas → gráficos antes de agregar upload.

## Alcance
- `app/global.R`: carga de paquetes/R y ruta de la DB local.
- `app/ui.R`: selector símbolo, rango fechas, benchmark opcional, cards de métricas, tabs de gráficos.
- `app/server.R`: reactivos, manejo DB vacía/símbolo inexistente, métricas y plots.
- `R/app_helpers.R`: helpers puros testeables (símbolos, rangos de fecha, benchmark, formato, lectura segura de DB).
- Tests testthat para helpers y para la lectura segura de una DB temporal.

Fuera de alcance: upload CSV (#10), Docker/deploy (#11), CI (#12), auth.

## Restricciones
- Python escribe SQLite, R lee SQLite: la app no invoca Python.
- Sin dependencias nuevas fuera de las ya declaradas (`shiny`, `ggplot2`, `DBI`, `RSQLite`, `testthat`).
- Ruta de DB: `data/sqlite/stocks.db` (artefacto local, no se commitea).

## Checklist
- [x] S1: Tests rojos de helpers (`filter_aligned_returns`, `load_symbols`, `load_prices`, `safe_metric_value`).
      Ruta: delegated (routing: direct inline; evidencia: 154 tests en `tests/testthat/test_app_helpers.R`).
- [x] S2: Implementar helpers + app (`R/app_helpers.R`, `app/global.R`, `app/ui.R`, `app/server.R`).
      Ruta: delegated (routing: direct inline, writers secuenciales; 4 archivos no triviales).
- [x] S3: Verificación (R + pytest + smoke) y docs/estado (`AGENTS.md`, `README.md`).

## Criterios de aceptación
- `Rscript -e "shiny::runApp('app')"` levanta sin errores.
- Con `data/sqlite/stocks.db` muestra MELI y sus métricas/gráficos.
- DB vacía o símbolo inexistente muestra un mensaje, no un crash.
- `Rscript tests/testthat.R` pasa.

## Checks
- `Rscript tests/testthat.R`
- `python -m pytest tests/ -q`
- Smoke manual: `Rscript -e "shiny::runApp('app')"` (documentar)

## Evidencia
- RED: `Rscript tests/testthat.R` → `[ FAIL 4 | PASS 141 ]` (funciones de helpers inexistentes).
- GREEN: `Rscript tests/testthat.R` → `[ FAIL 0 | WARN 0 | SKIP 0 | PASS 154 ]`.
- `python -m pytest tests/ -q` → 14 passed.
- Datos locales: ingestión MELI → 124 filas (2025-10-20 a 2026-04-17).
- Smoke `shiny::runApp` (headless): HTTP 200, título servido, sin errores en log.
- Smoke server (MELI): 124 precios → 123 retornos; `media=-0.0006795`, `desviacion_estandar=0.02583`,
  `exceso_curtosis=2.231 (leptocúrtica)`; los 3 plots devuelven objetos ggplot.
- Smoke server (DB vacía): símbolo no disponible y mensaje "No data found in local DB...".
- Smoke server (símbolo inexistente): 0 precios y mensaje "No prices found...", métricas en `N/A`.
- Smoke benchmark (DB temporal con AAA/BBB): `beta=0.9963`, `pearson=0.9945`; sin benchmark `N/A`.
- Smoke rango de fechas: 2026-01-01..2026-02-01 → 20 precios / 19 retornos; rango invertido → 0 filas y mensaje (sin crash).

## Próximo paso
Abrir PR con `Closes #5`; luego issue #10 (upload de CSV con SQLite por sesión).

