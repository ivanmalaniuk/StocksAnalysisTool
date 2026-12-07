# setup.R
# Prepara el entorno de R del proyecto.
# Se ejecuta una sola vez con: Rscript setup.R
#
# Cada elemento del vector `paquetes` es el nombre de un paquete de R.
# `c(...)` es la función de R que crea un vector (una colección ordenada de valores).
# `install.packages()` descarga e instala esos paquetes desde CRAN.
# El argumento `repos` indica el repositorio desde donde descargar.

paquetes <- c(
  "RSQLite",  # Permite conectar R con una base SQLite.
  "DBI",      # Define la interfaz estándar para hablar con bases de datos desde R.
  "shiny",    # Framework para construir la app web interactiva.
  "ggplot2",  # Librería de gráficos declarativos basada en la gramática de gráficos.
  "testthat"  # Framework de tests para R.
)

install.packages(paquetes, repos = "https://cran.rstudio.com/")

# `cat()` imprime un mensaje en la consola, similar a print() pero sin comillas.
cat("Entorno de R configurado correctamente.\n")
