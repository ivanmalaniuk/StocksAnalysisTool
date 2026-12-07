# Feature: Estadísticos básicos de retornos en R (Issue #3)

## Objetivo
Implementar estadísticas puras de una sola serie de retornos en R, con TDD, fórmulas documentadas y contrato de salida estable para la futura web.

## Problema
El proyecto ya calcula retornos (R/returns.R) pero no tiene métricas descriptivas. Se necesitan media, moda, varianza, desvío, asimetría y curtosis con definiciones explícitas y tests a mano.

## Por qué
La UI/Shiny y los gráficos (#4/#5) necesitan un contrato de métricas confiable y verificable.

## Alcance
- Crear `R/metrics.R` con funciones puras (R base): `mean_return`, `mode_return`, `variance_return`, `sd_return`, `skewness_return`, `kurtosis_return`, `return_metrics`, `metrics_labels`.
- Tests en `tests/testthat/test_metrics.R` (TDD rojo→verde).
- `docs/formulas.md` con fórmulas, convención N-1 vs N, diferencias con Excel y vectores de ejemplo.
- Actualizar `README.md` y `AGENTS.md` (referencia a fórmulas/estado).

Fuera de alcance: covarianza/Beta/Pearson (#9), gráficos (#4), Shiny (#5).

## Restricciones
- Definiciones de fuente de verdad del issue #3.
- Varianza/desvío muestral (N-1); puede usar `var()`/`sd()` documentando por qué.
- Asimetría/curtosis: momentos centrales con E=promedio (÷N) y σ_N = sqrt(Σ(R-μ)²/N).
- R base para momentos/moda; sin moments/e1071/PerformanceAnalytics.
- Comentarios extensos en español en .R.
- Sin commits a main; rama `feat/3-return-metrics`.

## Checklist (IDs estables)
- [x] M1: Crear tests testthat (rojo) para métricas, validaciones y moda.
- [x] M2: Implementar `R/metrics.R` con fórmulas y validaciones (verde).
- [x] M3: Agregar `docs/formulas.md` y referencias en README/AGENTS.
- [x] M4: Actualizar AGENTS/explicacion-proyecto y verificación final.

## Criterios de aceptación
- Tests pasan con vectores calculados a mano (incluye casos de error/NA).
- Contrato de salida: `media, moda, varianza, desviacion_estandar, asimetria, curtosis, exceso_curtosis, tipo_curtosis` + etiquetas.
- `Rscript tests/testthat.R` pasa.

## Checks aplicables
- `Rscript tests/testthat.R` (PASS, 80 tests)
- `python -m pytest tests/ -q` (PASS, 14 tests)

## Progreso / evidencia
- M1 (rojo): `test_metrics.R` con vectores manuales, N-1, NA, n corto, σ=0, leptocurtosis, moda unimodal y contrato. Falló por falta de `R/metrics.R` y luego por warnings esperados. (commit `f0c545b`)
- M2 (verde): `R/metrics.R` con R base; warnings para n insuficiente/σ=0. (commit `d4b6986`)
- M3: `docs/formulas.md`; README/AGENTS actualizados. (commit `d4b6986`)
- M4: AGENTS/explicacion-proyecto.md local actualizados; verificación final OK. (commit `a65a82a`)

## Siguiente paso
Abrir PR con `Closes #3`.
