# Fórmulas de estadísticos de retornos

Este documento define las fórmulas usadas por `R/metrics.R` (issue #3). Los nombres de salida del contrato son en español; las funciones/identificadores internos están en inglés.

## Convención base

- `R` = serie de retornos.
- Retorno simple (consistente con `R/returns.R` / issue #2):

  `R_t = P_t / P_{t-1} - 1`

- `N` = cantidad de retornos.
- Media (promedio): `μ = E[R] = (Σ R_i) / N`.

`E[·]` se usa como promedio aritmético (divide por `N`).

## Métricas

### Media

`media = μ = (Σ R_i) / N`

### Varianza (muestral)

`varianza = σ² = Σ (R_i - μ)² / (N-1)`

Se usa denominador `N-1` (corrección de Bessel) porque la media se estima desde la misma muestra. En R, `var()` usa `N-1`, por eso la implementación puede usar `var()`.

### Desvío estándar (muestral)

`desviacion_estandar = σ = sqrt(σ²)`

En R, `sd()` usa `N-1`, consistente con la varianza.

### Relación N vs N-1

Varianza poblacional del conjunto observado:

`σ²_N = Σ (R_i - μ)² / N`

Relación:

`σ²_(N-1) = σ²_N * N/(N-1)`

El test automatizado verifica esta equivalencia.

### Asimetría (momento central)

`asimetria = E[(R-μ)³] / σ_N³`

donde:

`σ_N = sqrt(Σ (R_i - μ)² / N)`

Se usa `σ_N` (denominador `N`) y `E[·]` como promedio (`/N`). Se implementa con R base.

### Curtosis (momento central, cruda)

`curtosis = E[(R-μ)⁴] / σ_N⁴`

- Curtosis cruda: una normal da `3`.
- Exceso: `exceso_curtosis = curtosis - 3`.

Clasificación (`tol = 0.1`):

- `leptocúrtica` si `exceso_curtosis > 0.1`
- `platicúrtica` si `exceso_curtosis < -0.1`
- `mesocúrtica` en otro caso

Siempre se devuelve el valor exacto del exceso.

### Moda

Para retornos continuos, la moda se estima como el pico de la densidad kernel:

`d <- density(R); moda = d$x[which.max(d$y)]`

Se usa el ancho de banda por defecto de `density()`. En datos continuos la moda es una estimación (depende del bandwidth), no un conteo discreto.

## Por qué puede diferir según la fuente

- `var()`/`sd()` de R, Excel (VAR.S/STDEV.S) y pandas (`ddof=1`) usan `N-1` para varianza/desvío muestral. Excel también tiene variantes poblacionales (VAR.P/STDEV.P, denominador `N`).
- La asimetría/curtosis de Excel (`SKEW`, `KURT`) usan correcciones muestrales distintas a los momentos centrales puros con denominador `N`; por eso no coinciden exactamente con las fórmulas de este proyecto.
- Por eso este proyecto documenta la convención explícita: desvío mostrado = muestral (`N-1`); momentos de asimetría/curtosis = centrales con `σ_N` (`N`).

## Vectores de ejemplo (calculados a mano)

### `R = c(-2, -1, 0, 1, 2)` (N=5, μ=0)

- varianza muestral = `(4+1+0+1+4)/(5-1) = 10/4 = 2.5`
- desvío = `sqrt(2.5) = 1.58113883`
- `σ_N = sqrt((4+1+0+1+4)/5) = sqrt(2)`
- asimetría = `0` (simétrica)
- curtosis = `((16+1+0+1+16)/5) / (sqrt(2)^4) = (6.8)/4 = 1.7`
- exceso = `1.7 - 3 = -1.3` (platicúrtica)

### `R = c(1, 2, 3, 4, 10)` (N=5, μ=4)

- desvíos: `-3, -2, -1, 0, 6`
- varianza muestral = `(9+4+1+0+36)/(4) = 12.5`
- desvío = `sqrt(12.5) = 3.53553391`
- `σ_N = sqrt((9+4+1+0+36)/5) = sqrt(10)`
- asimetría = `((-27)+(-8)+(-1)+0+216)/5 / (sqrt(10)^3) = 36/31.6227766 = 1.13841996`
- curtosis = `((81+16+1+0+1296)/5) / (sqrt(10)^4) = 278.8/100 = 2.788`
- exceso = `-0.212` (platicúrtica)

## Métricas de dos series (issue #9)

Para dos series alineadas por fecha `X` (activo) e `Y` (benchmark), con `N` pares válidos:

- Covarianza muestral:

`Cov(X,Y) = Σ (X_i - μx)(Y_i - μy) / (N-1)`

- Beta:

`Beta = Cov(R_activo, R_mercado) / Var(R_mercado)`

- Correlación de Pearson:

`r = Cov(X,Y) / (σx * σy)`

`σx` y `σy` usan desvío muestral (`N-1`), misma convención que la covarianza/varianza.

Alineación: inner join por fecha (intersección). No se rellenan fechas faltantes con 0. NA por pares se omiten solo con `na_rm = TRUE`.

## Casos no definidos / validación

- `NA`: error por defecto; se puede omitir solo con `na_rm = TRUE` explícito.
- Mínimo de datos: varianza/desvío requieren `N >= 2`; asimetría `N >= 3`; curtosis `N >= 4`.
- Si `σ_N == 0` (sin dispersión): asimetría y curtosis devuelven `NA` y emiten `warning`.
