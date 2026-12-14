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

# Ruta canónica de la base local (modo local). En modo web (#10) será temporal.
# `normalizePath(mustWork = FALSE)` arma la ruta absoluta aunque el archivo no exista.
DB_PATH <- normalizePath(file.path("..", "data", "sqlite", "stocks.db"), mustWork = FALSE)
