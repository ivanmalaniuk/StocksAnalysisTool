# Tests de R/plots.R
# Verifican que las funciones devuelven objetos ggplot y que se pueden construir
# sin error con ggplot_build() (sin snapshots ni plotly).

library(ggplot2)

source(file.path("..", "..", "R", "plots.R"))

test_that("plot_prices devuelve un ggplot construible", {
  prices_df <- data.frame(
    date = as.Date(c("2024-01-01", "2024-01-02", "2024-01-03")),
    close = c(100, 110, 105)
  )

  p <- plot_prices(prices_df)

  expect_s3_class(p, "ggplot")
  expect_silent(ggplot_build(p))
})

test_that("plot_returns_hist devuelve un ggplot construible y tiene densidad", {
  returns <- c(-0.02, -0.01, 0, 0.01, 0.02, 0.015)

  p <- plot_returns_hist(returns)

  expect_s3_class(p, "ggplot")
  built <- ggplot_build(p)
  # Debe tener al menos 2 capas: histograma + densidad.
  expect_gte(length(p$layers), 2)
})

test_that("plot_cumulative_returns devuelve un ggplot construible", {
  returns <- c(0.1, -0.05, 0.02)

  p <- plot_cumulative_returns(returns)

  expect_s3_class(p, "ggplot")
  expect_silent(ggplot_build(p))
})

test_that("plot_prices valida input vacío o columnas faltantes", {
  expect_error(plot_prices(data.frame(date = as.Date(character()), close = numeric())), "al menos 1 fila")
  expect_error(plot_prices(data.frame(date = as.Date("2024-01-01"))), "close")
})

test_that("plot_returns_hist valida vector vacío o NA", {
  expect_error(plot_returns_hist(numeric(0)), "al menos 2")
  expect_error(plot_returns_hist(c(0.01, NA)), "NA")
})

test_that("plot_cumulative_returns valida vector vacío o NA", {
  expect_error(plot_cumulative_returns(numeric(0)), "al menos 1")
  expect_error(plot_cumulative_returns(c(0.01, NA)), "NA")
})
