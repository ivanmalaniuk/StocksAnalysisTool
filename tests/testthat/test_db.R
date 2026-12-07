# Tests de R/db.R
# Verifican la lectura de símbolos y precios desde una base SQLite temporal.
#
# Se usa una DB temporal (archivo en tempdir()) para no tocar data/sqlite/stocks.db.
# DBI/RSQLite son los paquetes que permiten conectar R con SQLite.

library(DBI)
library(RSQLite)

source(file.path("..", "..", "R", "db.R"))

# Helper de test: crea una base SQLite temporal con el esquema mínimo del proyecto.
crear_db_temporal <- function() {
  ruta_db <- tempfile(fileext = ".db")
  con <- dbConnect(RSQLite::SQLite(), ruta_db)

  dbExecute(con, "
    CREATE TABLE stocks (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      symbol TEXT UNIQUE,
      name TEXT,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
  ")

  dbExecute(con, "
    CREATE TABLE stock_prices (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      stock_id INTEGER,
      date TEXT,
      close REAL,
      open REAL,
      high REAL,
      low REAL,
      volume REAL,
      change_pct REAL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (stock_id) REFERENCES stocks(id),
      UNIQUE(stock_id, date)
    )
  ")

  dbExecute(con, "INSERT INTO stocks (symbol, name) VALUES ('MELI', 'MercadoLibre')")
  dbExecute(con, "INSERT INTO stocks (symbol, name) VALUES ('AAPL', 'Apple')")

  # Insertamos filas desordenadas para MELI para verificar que get_prices ordena por fecha.
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (1, '2024-01-03', 99.0)")
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (1, '2024-01-01', 100.0)")
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (1, '2024-01-02', 110.0)")
  dbExecute(con, "INSERT INTO stock_prices (stock_id, date, close) VALUES (2, '2024-01-01', 200.0)")

  dbDisconnect(con)
  ruta_db
}

test_that("connect_db y disconnect_db abren y cierran una conexión SQLite", {
  ruta_db <- crear_db_temporal()
  on.exit(unlink(ruta_db), add = TRUE)

  con <- connect_db(ruta_db)

  expect_s4_class(con, "SQLiteConnection")
  expect_true(DBI::dbIsValid(con))

  disconnect_db(con)

  expect_false(DBI::dbIsValid(con))
})

test_that("list_symbols devuelve los símbolos disponibles", {
  ruta_db <- crear_db_temporal()
  on.exit(unlink(ruta_db), add = TRUE)
  con <- connect_db(ruta_db)
  on.exit(disconnect_db(con), add = TRUE)

  simbolos <- list_symbols(con)

  expect_true("MELI" %in% simbolos)
  expect_true("AAPL" %in% simbolos)
})

test_that("get_prices devuelve date y close ordenados por fecha para el símbolo pedido", {
  ruta_db <- crear_db_temporal()
  on.exit(unlink(ruta_db), add = TRUE)
  con <- connect_db(ruta_db)
  on.exit(disconnect_db(con), add = TRUE)

  precios <- get_prices(con, "MELI")

  expect_s3_class(precios, "data.frame")
  expect_equal(names(precios), c("date", "close"))
  expect_equal(nrow(precios), 3)
  # Verifica orden ascendente por fecha aunque en DB se insertaron desordenados.
  expect_equal(precios$date, as.Date(c("2024-01-01", "2024-01-02", "2024-01-03")))
  expect_equal(precios$close, c(100.0, 110.0, 99.0))
})

test_that("get_prices devuelve solo el símbolo pedido (no mezcla datos de otro)", {
  ruta_db <- crear_db_temporal()
  on.exit(unlink(ruta_db), add = TRUE)
  con <- connect_db(ruta_db)
  on.exit(disconnect_db(con), add = TRUE)

  precios <- get_prices(con, "AAPL")

  expect_equal(nrow(precios), 1)
  expect_equal(precios$close, c(200.0))
})

test_that("get_prices devuelve data.frame vacío controlado para símbolo inexistente", {
  ruta_db <- crear_db_temporal()
  on.exit(unlink(ruta_db), add = TRUE)
  con <- connect_db(ruta_db)
  on.exit(disconnect_db(con), add = TRUE)

  precios <- get_prices(con, "NOEXISTE")

  expect_s3_class(precios, "data.frame")
  expect_equal(names(precios), c("date", "close"))
  expect_equal(nrow(precios), 0)
})
