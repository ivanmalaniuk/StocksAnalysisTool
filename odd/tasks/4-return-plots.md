# Feature: Gráficos de precio y retornos (Issue #4)

## Objetivo
Agregar funciones puras de plotting con ggplot2 para precio, distribución de retornos y retornos acumulados.

## Alcance
- `R/plots.R`: `plot_prices()`, `plot_returns_hist()` (histograma + densidad), `plot_cumulative_returns()`.
- Tests `tests/testthat/test_plots.R` (ggplot object, ggplot_build sin error, casos borde).
- Actualizar README/AGENTS/explicacion-proyecto.

Fuera de alcance: Shiny, upload, deploy.

## Restricciones
- ggplot2; funciones puras (devuelven ggplot, sin print/guardar).
- Labels/títulos en inglés; comentarios en español.
- Sin plotly/vdiffr/snapshots.

## Checklist
- [x] P1: Tests rojos.
- [x] P2: Implementación verde.
- [x] P3: Docs/estado/verificación.

## Checks
- `Rscript tests/testthat.R` (PASS, 124 tests)
- `python -m pytest tests/ -q` (PASS, 14 tests)

## Evidencia
- P1 (rojo): `tests/testthat/test_plots.R` cubre plot_prices/hist+cumulative, ggplot_build, y validaciones. Falló por falta de `R/plots.R`. Commit `b5aa078`.
- P2 (verde): `R/plots.R` implementa plots puros con ggplot2; `plot_returns_hist` incluye histograma + densidad (nota issue #4). Commit `6f65fc2`.
- P3: AGENTS/README/explicacion-proyecto local actualizados; checks en verde.
