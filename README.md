# StocksAnalysisTool

Herramienta de análisis cuantitativo financiero. Toma CSV históricos de Investing.com, los normaliza, los guarda en SQLite y calcula métricas como media, mediana, desvío, varianza, covarianza, Beta y curtosis. El objetivo final es una app web donde cualquier usuario sube su CSV y ve el análisis.

## Estado actual

- Ingestión Python: CLI mergeada (PR #15, issue #8).
- Tests de ingestión: `pytest`, 14 tests pasando.
- Capa R: mergeada (PR #14, #16, #17 y #18; issues #2, #3, #9 y #4).
- Tests de R: `testthat`, 230 tests pasando.
- App Shiny local: en PR (issue #5).
- Subida de CSV con SQLite temporal: en PR (issue #10).
- Docker, deploy y CI: pendientes (issues #11 y #12).

## Arquitectura

La regla principal es simple:

```text
Python escribe SQLite. R lee SQLite. No se llaman entre sí.
```

Eso permite testear cada lado por separado y mantener una única dependencia compartida: la base de datos.

```text
CSV de Investing.com
        ↓
scripts/ingestion/load_csv.py   (Python + pandas)
        ↓
data/sqlite/stocks.db           (SQLite local)
        ↓
R/                              (funciones puras: db, returns, metrics, plots)
        ↓
app/                            (Shiny)
```

En modo web, la base compartida no se usa: cada sesión trabaja con una SQLite temporal.

## Estructura

```text
StocksAnalysisTool/
├── app/                         # Shiny (global.R, ui.R, server.R)
├── data/
│   ├── original_files/          # CSVs originales de Investing.com
│   ├── processed/               # Exportaciones futuras
│   └── sqlite/                  # Base local stocks.db (no se commitea)
├── odd/tasks/                   # Documentos de trabajo por issue
├── scripts/
│   └── ingestion/               # Python: CSV → SQLite
├── src/                         # Código R viejo, se reemplaza por R/
├── tests/                       # Tests de Python
├── R/                           # Funciones puras de R (issue #2)
├── setup.R                      # Instalación de paquetes de R
├── requirements.txt             # Dependencias Python
└── README.md
```

## Requisitos

- Python 3 con `pandas`.
- R 4.x con `RSQLite`, `DBI`, `shiny`, `ggplot2` y `testthat`.

## Setup

Python:

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
pip install -r requirements-dev.txt
```

R:

```bash
Rscript setup.R
```

## Comandos útiles

Tests de Python:

```bash
python -m pytest tests/ -q
```

Ingestión de un CSV:

```bash
python scripts/ingest.py --csv "data/original_files/MercadoLibre Stock Price History.csv" \
  --db data/sqlite/stocks.db --symbol MELI
```

El comando crea las tablas si no existen y es idempotente: reingestar el mismo CSV no duplica filas (`UNIQUE(stock_id, date)`).

Tests de R (cuando exista el runner del issue #2):

```bash
Rscript tests/testthat.R
```

App Shiny:

```bash
Rscript -e "shiny::runApp('app')"
```

La app lee la base local. Si está vacía, muestra un mensaje: primero ingestá un CSV con el comando de arriba.
Permite elegir símbolo, rango de fechas y un benchmark opcional (si hay más de un símbolo cargado).

### Subida de CSV (modo web)

En "Data source" se elige "Upload CSV": se sube un CSV de Investing.com, se indica el símbolo y se carga.
La app crea una SQLite temporal por sesión (`tempfile()`), invoca `scripts/ingest.py` con `system2()` y
borra la base al cerrar la sesión. **El flujo de subida nunca escribe en `data/sqlite/stocks.db`.**

Validaciones: extensión `.csv`, tamaño máximo 10 MB, columnas mínimas
(`Date, Price, Open, High, Low, Vol., Change %`) y al menos una fila de datos.
Los errores de Python se muestran en la app; un CSV inválido no rompe la sesión.

## Base de datos

La base local canónica es `data/sqlite/stocks.db`. No se commitea porque es un artefacto generado. Las tablas son:

- `stocks(id, symbol, name, created_at)`.
- `stock_prices(id, stock_id, date, close, open, high, low, volume, change_pct, created_at)`, con unicidad por `(stock_id, date)`.

## Metodología

El proyecto sigue TDD:

```text
RED   → test que falla
GREEN → implementación mínima
BLUE  → refactor sin cambiar comportamiento
```

Convenciones:

- Un issue = una rama = un PR.
- Commits en inglés con Conventional Commits.
- Código e identificadores en inglés.
- Comentarios de R, issues y PRs en español.
- Beta, varianza y curtosis se testean con valores calculados a mano y definiciones documentadas.

## Fórmulas estadísticas

Las definiciones de métricas de retornos (media, varianza/desvío muestral N-1, asimetría/curtosis por momentos centrales, moda por densidad) y métricas de dos series (covarianza, Beta, Pearson, alineación por fecha) están documentadas en [`docs/formulas.md`](docs/formulas.md).

## Documentación local

`explicacion-proyecto.md` es una guía de estudio mantenida fuera del repo. Se excluye con `.git/info/exclude`, no con `.gitignore`.

## Roadmap

1. #7 Housekeeping.
2. #8 CLI de ingestión y hardening de tests.
3. #2 Capa de datos R y retornos.
4. #3 Estadísticos básicos.
5. #9 Covarianza, Beta y curtosis con benchmark.
6. #4 Gráficos con ggplot2.
7. #5 Shiny local.
8. #10 Subida de CSV con SQLite temporal.
9. #11 Docker y deploy.
10. #12 CI.
