# Tests de R/returns.R
# Verifican el cálculo de retornos simples y logarítmicos sobre vectores/precios.
#
# `test_that(desc, code)` define un caso de prueba: `desc` describe el comportamiento esperado.
# `expect_equal()` compara el resultado real con el esperado (con tolerancia numérica por defecto).

# Cargamos el código bajo prueba. `source()` ejecuta el archivo R para que las funciones queden disponibles.
source(file.path("..", "..", "R", "returns.R"))

test_that("simple_returns calcula retornos simples sobre un vector numérico", {
  # Ejemplo calculado a mano: (110/100 - 1) = 0.10, (99/110 - 1) = -0.10
  precios <- c(100, 110, 99)

  resultado <- simple_returns(precios)

  expect_equal(resultado, c(0.10, -0.10))
})

test_that("simple_returns devuelve longitud n - 1 y no incluye NA inicial", {
  precios <- c(50, 55, 60, 54)

  resultado <- simple_returns(precios)

  expect_length(resultado, 3)
  expect_false(any(is.na(resultado)))
})

test_that("simple_returns ordena por fecha cuando recibe un data.frame con date y close", {
  # Filas desordenadas a propósito: la función debe ordenar por fecha antes de calcular.
  precios_df <- data.frame(
    date = as.Date(c("2024-01-03", "2024-01-01", "2024-01-02")),
    close = c(99, 100, 110)
  )

  resultado <- simple_returns(precios_df)

  # Orden correcto por fecha: 100, 110, 99 => retornos 0.10, -0.10
  expect_equal(resultado, c(0.10, -0.10))
})

test_that("simple_returns devuelve vector vacío cuando hay menos de 2 precios", {
  expect_equal(simple_returns(c(100)), numeric(0))
  expect_equal(simple_returns(numeric(0)), numeric(0))
})

test_that("log_returns calcula retornos logarítmicos", {
  # log(110/100) y log(99/110)
  precios <- c(100, 110, 99)

  resultado <- log_returns(precios)

  expect_equal(resultado, c(log(110 / 100), log(99 / 110)))
})
