# Feature: Covarianza, Beta y correlación de Pearson (Issue #9)

## Objetivo
Agregar métricas de dos series (covarianza, Beta, Pearson) y alineación por fecha, con TDD y definiciones explícitas.

## Problema
#3 cubre una sola serie; falta comparar activo vs benchmark para Beta y correlación.

## Alcance
- `R/metrics.R`: `covariance_returns()`, `beta()`, `pearson_correlation()` (nombres internos en inglés; fórmulas N-1).
- `R/returns.R` o nuevo helper: `aligned_returns()` (inner join por fecha, sin fill 0).
- Tests testthat a mano (incluye fechas desalineadas, NA por pares, varianza/desvío 0, n insuficiente).
- Actualizar `docs/formulas.md`, README/AGENTS.

Fuera de alcance: curtosis (ya en #3), Sharpe, regresión, API.

## Definiciones (fuente de verdad)
- Retorno simple `P_t/P_{t-1}-1`.
- N = pares alineados.
- Covarianza muestral: `Cov(X,Y)=Σ(X-μx)(Y-μy)/(N-1)`.
- Beta: `Cov(Ra,Rm)/Var(Rm)`.
- Pearson: `Cov(X,Y)/(σx*σy)`, σ muestral (N-1).
- NA: omitir por pares cuando se pida; documentar.

## Checklist
- [x] B1: Tests rojos (covarianza/pearson/beta/alineación/errores).
- [x] B2: Implementación verde.
- [x] B3: Docs/AGENTS/explicacion-proyecto y verificación.

## Checks
- `Rscript tests/testthat.R` (PASS, 110 tests)
- `python -m pytest tests/ -q` (PASS, 14 tests)

## Evidencia
- B1 (rojo): tests nuevos de pares/alineación; fallaron por funciones inexistentes (`covariance_returns`/`aligned_returns`). Commit `b1c8bb8`.
- B2 (verde): `R/metrics.R` + `R/db.R` implementados; ajuste de valor esperado de beta al cálculo manual correcto. Commits `3c02d2a`, `8b58b4f`.
- B3: docs/README/AGENTS/explicacion-proyecto actualizados.
