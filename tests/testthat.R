# Ejecuta la suite de tests de R con testthat.
# Se corre desde la raíz del proyecto con: Rscript tests/testthat.R
#
# `library(testthat)` carga el framework de testing.
# `test_dir()` busca y ejecuta todos los archivos test-*.R dentro del directorio indicado.
library(testthat)

test_dir("tests/testthat")
