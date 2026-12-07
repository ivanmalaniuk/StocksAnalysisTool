# Tests de alineación por fecha (issue #9).

library(DBI)
library(RSQLite)

source(file.path("..", "..", "R", "db.R"))

crear_db_alineacion <- function() {
  ruta_db <- tempfile(fileext = ".db")
  con <- dbConnect(RSQLite::SQLite(), ruta_db)
  dbExecute(con, "CREATE TABLE stocks (id INTEGER PRIMARY KEY AUTOINCREMENT, symbol TEXT UNIQUE, name TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
  dbExecute(con, "CREATE TABLE stock_prices (id INTEGER PRIMARY KEY AUTOINCREMENT, stock_id INTEGER, date TEXT, close REAL, open REAL, high REAL, low REAL, volume REAL, change_pct REAL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, FOREIGN KEY (stock_id) REFERENCES stocks(id), UNIQUE(stock_id, date))")
  dbExecute(con, "INSERT INTO stocks (symbol, name) VALUES ('AAA', 'Activo A')")
  dbExecute(con, "INSERT INTO stocks (symbol, name) VALUES ('BBB', 'Benchmark B')")
  # AAA tiene 2024-01-01..04
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (1, '2024-01-01', 100)")
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (1, '2024-01-02', 110)")
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (1, '2024-01-03', 99)")
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (1, '2024-01-04', 120)")
  # BBB falta 2024-01-03 y tiene una fecha extra 2024-01-05
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (2, '2024-01-01', 50)")
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (2, '2024-01-02', 55)")
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (2, '2024-01-04', 60)")
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (2, '2024-01-05', 61)")
  dbDisconnect(con)
  ruta_db
}

test_that("aligned_returns usa intersección de fechas y no rellena con 0", {
  ruta_db <- crear_db_alineacion()
  on.exit(unlink(ruta_db), add = TRUE)
  con <- connect_db(ruta_db)
  on.exit(disconnect_db(con), add = TRUE)

  aligned <- aligned_returns(con, "AAA", "BBB")

  expect_s3_class(aligned, "data.frame")
  expect_equal(names(aligned), c("date", "stock_close", "benchmark_close", "stock_return", "benchmark_return"))
  # Solo fechas comunes: 01,02,04 (03 falta en BBB, 05 falta en AAA)
  # Retornos calculados sobre cierres alineados: 100,110,120 y 50,55,60
  expect_equal(aligned$date, as.Date(c("2024-01-02", "2024-01-04")))
  expect_equal(aligned$stock_close, c(110, 120))
  expect_equal(aligned$benchmark_close, c(55, 60))
  expect_equal(aligned$stock_return, c(110/100 - 1, 120/110 - 1))
  expect_equal(aligned$benchmark_return, c(55/50 - 1, 60/55 - 1))
})

test_that("aligned_returns devuelve vacío controlado si no hay intersección", {
  ruta_db <- crear_db_alineacion()
  on.exit(unlink(ruta_db), add = TRUE)
  con <- connect_db(ruta_db)
  on.exit(disconnect_db(con), add = TRUE)

  # CCC no existe
  aligned <- aligned_returns(con, "AAA", "CCC")
  expect_equal(nrow(aligned), 0)
  expect_equal(names(aligned), c("date", "stock_close", "benchmark_close", "stock_return", "benchmark_return"))
})
