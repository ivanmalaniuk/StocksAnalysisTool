# Tests de helpers de la app Shiny (issue #5).
# Helpers puros: sin sesión Shiny. Las lecturas de DB usan una base temporal.

library(DBI)
library(RSQLite)

source(file.path("..", "..", "R", "db.R"))
source(file.path("..", "..", "R", "app_helpers.R"))

test_that("available_symbols devuelve vector vacío controlado", {
  expect_equal(available_symbols(character(0)), character(0))
  expect_equal(available_symbols(NULL), character(0))
})

test_that("filter_prices_by_date filtra rango inclusive", {
  prices <- data.frame(
    date = as.Date(c("2024-01-01", "2024-01-02", "2024-01-03")),
    close = c(100, 110, 120)
  )

  out <- filter_prices_by_date(prices, from = "2024-01-02", to = "2024-01-03")

  expect_equal(nrow(out), 2)
  expect_equal(out$date, as.Date(c("2024-01-02", "2024-01-03")))
  expect_equal(out$close, c(110, 120))
})

test_that("filter_prices_by_date maneja límites NULL y df vacío", {
  empty <- data.frame(date = as.Date(character()), close = numeric())
  expect_equal(nrow(filter_prices_by_date(empty, NULL, NULL)), 0)

  prices <- data.frame(date = as.Date(c("2024-01-01", "2024-01-02")), close = c(1, 2))
  out <- filter_prices_by_date(prices, from = NULL, to = NULL)
  expect_equal(nrow(out), 2)
})

test_that("filter_prices_by_date acepta límites Date (input de Shiny)", {
  prices <- data.frame(
    date = as.Date(c("2024-01-01", "2024-01-02", "2024-01-03")),
    close = c(100, 110, 120)
  )

  out <- filter_prices_by_date(prices, from = as.Date("2024-01-02"), to = as.Date("2024-01-03"))

  expect_equal(nrow(out), 2)
  expect_equal(out$close, c(110, 120))
})

test_that("benchmark_choices excluye símbolo seleccionado y maneja caso único", {
  expect_equal(benchmark_choices(c("AAPL", "MELI"), "MELI"), c("None", "AAPL"))
  expect_equal(benchmark_choices(c("MELI"), "MELI"), c("None"))
  expect_equal(benchmark_choices(character(0), "MELI"), c("None"))
})

test_that("format_metric formatea números y NA de forma segura", {
  expect_equal(format_metric(0.0233333, digits = 4), "0.02333")
  expect_equal(format_metric(NA_real_), "N/A")
  expect_equal(format_metric("platicúrtica"), "platicúrtica")
})

test_that("safe_metric_value extrae métricas y devuelve NA cuando falta", {
  metrics <- list(media = 0.01, varianza = 0.02)

  expect_equal(safe_metric_value(metrics, "media"), 0.01)
  expect_true(is.na(safe_metric_value(metrics, "beta")))
  expect_true(is.na(safe_metric_value(NULL, "media")))
  expect_true(is.na(safe_metric_value("no-es-lista", "media")))
})

test_that("filter_aligned_returns filtra por fecha inclusive", {
  aligned <- data.frame(
    date = as.Date(c("2024-01-01", "2024-01-02", "2024-01-03")),
    stock_return = c(0.01, 0.02, 0.03),
    benchmark_return = c(0.005, 0.006, 0.007)
  )

  out <- filter_aligned_returns(aligned, from = "2024-01-02", to = "2024-01-02")

  expect_equal(nrow(out), 1)
  expect_equal(out$stock_return, 0.02)
  expect_equal(filter_aligned_returns(aligned, NULL, NULL), aligned)
})

# Helper de test: base temporal con esquema y filas opcionales.
crear_db_app_temporal <- function(symbol = NULL, n_prices = 0) {
  ruta_db <- tempfile(fileext = ".db")
  con <- dbConnect(RSQLite::SQLite(), ruta_db)

  dbExecute(con, "CREATE TABLE stocks (id INTEGER PRIMARY KEY AUTOINCREMENT, symbol TEXT UNIQUE, name TEXT, created_at TIMESTAMP)")
  dbExecute(con, "CREATE TABLE stock_prices (id INTEGER PRIMARY KEY AUTOINCREMENT, stock_id INTEGER, date TEXT, close REAL, open REAL, high REAL, low REAL, volume REAL, change_pct REAL, created_at TIMESTAMP)")

  if (!is.null(symbol)) {
    dbExecute(con, "INSERT INTO stocks (symbol, name) VALUES (?, ?)", params = list(symbol, symbol))
    if (n_prices > 0) {
      fechas <- as.character(as.Date("2024-01-01") + seq_len(n_prices) - 1)
      for (i in seq_len(n_prices)) {
        dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (1, ?, ?)",
                  params = list(fechas[[i]], 100 + i))
      }
    }
  }

  dbDisconnect(con)
  ruta_db
}

test_that("load_symbols devuelve character(0) con DB ausente o sin tablas", {
  # Archivo que no existe.
  expect_equal(load_symbols(tempfile(fileext = ".db")), character(0))

  # Archivo SQLite válido pero sin el esquema del proyecto.
  ruta_vacia <- tempfile(fileext = ".db")
  con <- dbConnect(RSQLite::SQLite(), ruta_vacia)
  dbDisconnect(con)
  expect_equal(load_symbols(ruta_vacia), character(0))
})

test_that("load_symbols y load_prices leen una DB temporal con datos", {
  ruta_db <- crear_db_app_temporal(symbol = "MELI", n_prices = 3)

  expect_equal(load_symbols(ruta_db), "MELI")

  precios <- load_prices("MELI", ruta_db)
  expect_equal(nrow(precios), 3)
  expect_equal(names(precios), c("date", "close"))
  expect_equal(precios$close, c(101, 102, 103))
})

test_that("load_prices devuelve data.frame vacío ante símbolo inexistente", {
  ruta_db <- crear_db_app_temporal(symbol = "MELI", n_prices = 2)

  precios <- load_prices("NOEXISTE", ruta_db)
  expect_equal(nrow(precios), 0)
  expect_equal(names(precios), c("date", "close"))
})
