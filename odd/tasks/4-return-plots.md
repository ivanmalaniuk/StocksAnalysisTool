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
- [ ] P1: Tests rojos.
- [ ] P2: Implementación verde.
- [ ] P3: Docs/estado/verificación.

## Checks
- `Rscript tests/testthat.R`
- `python -m pytest tests/ -q`

## Evidencia
- pendiente
