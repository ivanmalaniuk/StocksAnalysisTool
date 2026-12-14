# app/global.R
# Punto de carga global de la app Shiny.
#
# Shiny ejecuta este archivo una vez al iniciar la app (antes de ui/server).
# Aquí cargamos paquetes, funciones puras de R/ y configuración compartida.

library(shiny)

# Cargamos funciones puras del proyecto.
# Las rutas son relativas al directorio app/ porque shiny::runApp('app') usa
# ese directorio como working directory.
source("../R/db.R")
source("../R/returns.R")
source("../R/metrics.R")
source("../R/plots.R")
source("../R/app_helpers.R")
source("../R/upload_helpers.R")

# Raíz del repositorio: la app vive en app/, así que el padre es la raíz.
APP_ROOT <- normalizePath("..", mustWork = FALSE)

# CLI de Python que llena la SQLite (lo invoca server.R con system2()).
INGEST_SCRIPT <- file.path(APP_ROOT, "scripts", "ingest.py")

# Ruta canónica de la base local (modo local). En modo web (#10) cada sesión usa
# una SQLite temporal creada con tempfile().
# `DB_PATH` permite override por entorno (Docker/Render, issue #11).
# `normalizePath(mustWork = FALSE)` arma la ruta absoluta aunque el archivo no exista.
DB_PATH <- normalizePath(
  Sys.getenv("DB_PATH", unset = file.path("..", "data", "sqlite", "stocks.db")),
  mustWork = FALSE
)
