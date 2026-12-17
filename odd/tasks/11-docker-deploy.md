# Feature: Dockerfile y deploy en Render (Issue #11)

## Objetivo
Empaquetar la app Shiny completa (R + Python + SQLite) en una sola imagen Docker y
dejarla lista para el primer deploy en Render, sin secretos ni bases commiteadas.

## Problema / Por qué
La app hoy corre solo en la máquina local con R y Python instalados a mano. El objetivo
final es una web pública: hace falta un artefacto reproducible que incluya las dos
runtimes y arranque en el puerto que el host inyecte.

## Alcance
- `Dockerfile`: `rocker/r-ver:4.5.3`, venv de Python, paquetes R desde P3M (binarios de
  bookworm), health check y CMD de Shiny en `0.0.0.0`.
- `.dockerignore`: fuera `.git`, `data/`, `odd/`, `docs/`, caches y el archivo de estudio local.
- `render.yaml`: Web Service Docker, plan free, health check en `/`, `DB_PATH=/tmp/stocks.db`.
- `app/global.R`: `DB_PATH` configurable por entorno, con el default local intacto.
- `README.md` y `AGENTS.md`: build, run, variables, pasos de Render y decisiones.

Fuera de alcance: HTTPS/dominio propio, deploy desde CI, base gestionada, CI (#12).

## Restricciones
- Una sola imagen con R y Python; el flujo web sigue usando una SQLite temporal por sesión.
- Shiny escucha en `0.0.0.0`; el puerto sale de `PORT`.
- No se commitean bases de datos ni secretos; `data/` queda fuera del contexto de build.
- Sin dependencias nuevas de la app: solo se instalan las ya declaradas.

## Checklist
- [x] D1: `Dockerfile` + `.dockerignore` + `DB_PATH` por entorno en `app/global.R`.
- [x] D2: `render.yaml` + documentación de build, run y deploy.
- [x] D3: Verificación build, run, HTTP, suite dentro de la imagen, subida end-to-end,
      override de `PORT` y `DB_PATH`, y limpieza de contenedores.

## Criterios de aceptación
- `docker build -t stocks-analysis .` funciona.
- `docker run -p 3838:3838 stocks-analysis` levanta la app.
- `curl` responde 200.
- La subida de CSV funciona en el contenedor con DB temporal.
- No se commitean DB ni secretos.

## Checks
- `docker build -t stocks-analysis .`
- `docker run -d --name sat -p 3838:3838 stocks-analysis` + `curl` + health check.
- `docker run --rm stocks-analysis Rscript tests/testthat.R`
- `docker run -d -e PORT=4000 -p 4000:4000 stocks-analysis` + `curl`.
- `docker run --rm -e DB_PATH=/tmp/x.db -w /app/app stocks-analysis Rscript -e 'source("global.R"); cat(DB_PATH)'`

## Excepción TDD
La infraestructura de build y deploy no tiene un test unitario rojo posible. En su lugar se
corre verificación proporcional: build real, arranque del contenedor, HTTP 200, health check,
la suite completa dentro de la imagen (que incluye la subida real con Python) y overrides de
`PORT`/`DB_PATH`.

## Evidencia
- Build: OK (`rocker/r-ver:4.5.3`), imagen final 2.01 GB, layers de dependencias reutilizados.
- `docker run -p 3838:3838` → `GET /` status 200, HTML con "Stocks Analysis Tool".
- Health check de Docker: `healthy`.
- Suite dentro de la imagen: `[ FAIL 0 | WARN 0 | SKIP 0 | PASS 231 ]`.
  Incluye `test_server_upload.R` (7 tests con `testServer`) y la integración real con
  `scripts/ingest.py`, así que la subida de CSV con SQLite temporal queda probada en el contenedor.
- Hallazgo durante la verificación: el primer run en el contenedor dio `SKIP 4` porque los tests
  del CLI usaban `Sys.which("python")` y la imagen solo tiene `python3` + venv. Se corrigió el
  guard a `find_python()` en PR #21 (commit `6dd067d`) y el test de aislamiento pasó a usar una
  DB local temporal propia. Ahora `SKIP 0`.
- Override `PORT=4000` → status 200 y `healthy` en el puerto 4000.
- Override `DB_PATH=/tmp/x.db` → `DB_PATH= /tmp/x.db`.
- `.dockerignore` excluye `data/`, `.git`, `odd/`, `docs/` y el archivo de estudio local: no se
  copian bases ni material privado a la imagen.
- Contenedores `sat` y `sat2` eliminados al terminar.

## Commits
- `2965096` chore: add docker image and render blueprint
- `0df32ba` docs: document docker build and render deploy

## Incidente de entrega (PR #22)
El PR #22 se mergeó sobre `feat/10-csv-upload` once segundos **después** de que el PR #21
mergeara esa rama a `main`. Resultado: los commits de Docker quedaron en una rama ya
integrada y nunca llegaron a `main`. El issue #11 se cerró igual.

Estado confirmado: `git ls-tree origin/main` no lista `Dockerfile`, `render.yaml` ni
`.dockerignore`; `git merge-base --is-ancestor 0df32ba origin/main` falla.

Recuperación: PR `feat/11-docker-deploy` → `main`. Diff contra `origin/main`: 7 archivos,
236 líneas. Verificación repetida antes del PR: `pytest` 14 passed,
`testthat` `[ FAIL 0 | WARN 0 | SKIP 0 | PASS 231 ]`.

## Próximo paso
Mergear el PR #23 (`feat/11-docker-deploy` → `main`). Después, issue #12 (CI), que también necesita
el scope `workflow` de `gh`.
