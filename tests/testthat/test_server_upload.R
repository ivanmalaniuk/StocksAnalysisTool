# Tests del flujo reactivo de subida de CSV (issue #10).
#
# A diferencia de test_upload_helpers.R (helpers puros), este archivo ejercita
# server() con shiny::testServer: selección de la base activa, errores de
# validación, limpieza al volver a modo local y al cerrar la sesión.
#
# La DB local se crea como archivo temporal con el esquema real, así el test de
# aislamiento corre siempre (no depende de data/sqlite/stocks.db, que no se commitea).

library(shiny)
library(DBI)
library(RSQLite)

source(file.path("..", "..", "R", "db.R"))
source(file.path("..", "..", "R", "returns.R"))
source(file.path("..", "..", "R", "metrics.R"))
source(file.path("..", "..", "R", "app_helpers.R"))
source(file.path("..", "..", "R", "upload_helpers.R"))

RUTA_SERVER <- file.path("..", "..", "app", "server.R")
RUTA_INGEST <- normalizePath(file.path("..", "..", "scripts", "ingest.py"), mustWork = FALSE)

# Crea un server con sus globales (DB_PATH, INGEST_SCRIPT) aislados por test.
# sys.source() evalúa server.R en un entorno propio, así cada test tiene su
# propia DB local y no comparte estado con los demás.
server_con <- function(db_path, ingest = RUTA_INGEST) {
  entorno <- new.env(parent = globalenv())
  entorno$DB_PATH <- db_path
  entorno$INGEST_SCRIPT <- ingest
  sys.source(RUTA_SERVER, envir = entorno)
  entorno$server
}

# Fixture: CSV mínimo con el formato de Investing.com.
csv_subida <- function(n_filas = 3) {
  ruta <- tempfile(fileext = ".csv")
  lineas <- '"Date","Price","Open","High","Low","Vol.","Change %"'
  for (i in seq_len(n_filas)) {
    lineas <- c(lineas, sprintf(
      '"04/%02d/2026","1,85%d.83","1,850.19","1,875.00","1,832.50","360.96K","1.85%%"',
      i, i
    ))
  }
  writeLines(lineas, ruta, useBytes = TRUE)
  ruta
}

# Fixture: DB local con el esquema real de R/db.R y un símbolo ya cargado.
db_local_fixture <- function(simbolo = "LOCAL") {
  ruta <- tempfile(fileext = ".db")
  con <- DBI::dbConnect(RSQLite::SQLite(), ruta)
  DBI::dbExecute(con, "CREATE TABLE stocks (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    symbol TEXT NOT NULL UNIQUE,
    name TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  )")
  DBI::dbExecute(con, "CREATE TABLE stock_prices (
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
    UNIQUE(stock_id, date)
  )")
  DBI::dbExecute(con, "INSERT INTO stocks (symbol, name) VALUES (?, ?)", params = list(simbolo, simbolo))
  DBI::dbDisconnect(con)
  ruta
}

# Fixture: lo que fileInput entrega en input$csv_upload.
archivo_subido <- function(path, nombre = "MELI.csv") {
  list(datapath = path, name = nombre, size = file.info(path)$size, type = "text/csv")
}

test_that("server: una subida válida usa una DB temporal y no la local", {
  skip_if(!nzchar(find_python()), "python no disponible")

  db_local <- db_local_fixture()
  srv <- server_con(db_local)
  # 5 precios -> 4 retornos: curtosis definida, sin warnings.
  csv <- csv_subida(5)

  testServer(srv, {
    session$setInputs(data_mode = "upload", upload_symbol = " meli ",
                      csv_upload = archivo_subido(csv, "MELI.csv"), ingest_upload = 1)

    db <- session_db()
    expect_false(is.null(db))
    expect_false(identical(db, db_local))
    expect_true(file.exists(db))

    expect_equal(symbols_data(), "MELI")
    # testServer no propaga updateSelectInput; el símbolo se fija a mano.
    session$setInputs(symbol = "MELI")
    expect_equal(nrow(prices_data()), 5)
    expect_length(returns_data(), 4)
    expect_match(output$status_ui$html, "Loaded MELI")

    # El modo local sigue intacto y disponible.
    session$setInputs(data_mode = "local")
    expect_equal(symbols_data(), "LOCAL")
  })
})

test_that("server: un CSV inválido muestra error y la sesión sigue usable", {
  skip_if(!nzchar(find_python()), "python no disponible")

  srv <- server_con(db_local_fixture())
  csv_malo <- tempfile(fileext = ".csv")
  writeLines(c('"Date","Price"', '"04/01/2026","1.0"'), csv_malo)
  csv_ok <- csv_subida(3)

  testServer(srv, {
    session$setInputs(data_mode = "upload", upload_symbol = "MELI",
                      csv_upload = archivo_subido(csv_malo, "malo.csv"), ingest_upload = 1)

    expect_null(session_db())
    expect_match(output$status_ui$html, "Missing required columns")

    # La sesión no se rompió: la siguiente subida válida funciona.
    session$setInputs(csv_upload = archivo_subido(csv_ok, "MELI.csv"), ingest_upload = 2)
    expect_false(is.null(session_db()))
    expect_equal(symbols_data(), "MELI")
    expect_match(output$status_ui$html, "Loaded MELI")
  })
})

test_that("server: sin archivo o con símbolo inválido muestra una advertencia", {
  srv <- server_con(db_local_fixture())

  testServer(srv, {
    session$setInputs(data_mode = "upload", upload_symbol = "MELI",
                      csv_upload = NULL, ingest_upload = 1)
    expect_null(session_db())
    expect_match(output$status_ui$html, "Choose a .csv file first")

    session$setInputs(csv_upload = archivo_subido(csv_subida()),
                      upload_symbol = "MELI;", ingest_upload = 2)
    expect_null(session_db())
    expect_match(output$status_ui$html, "valid symbol")
  })
})

test_that("server: volver a modo local borra la DB temporal", {
  skip_if(!nzchar(find_python()), "python no disponible")

  srv <- server_con(db_local_fixture())
  csv <- csv_subida(3)

  testServer(srv, {
    session$setInputs(data_mode = "upload", upload_symbol = "MELI",
                      csv_upload = archivo_subido(csv), ingest_upload = 1)
    db <- session_db()
    expect_true(file.exists(db))

    session$setInputs(data_mode = "local")
    expect_null(session_db())
    expect_false(file.exists(db))
  })
})

test_that("server: cerrar la sesión borra la DB temporal", {
  skip_if(!nzchar(find_python()), "python no disponible")

  srv <- server_con(db_local_fixture())
  csv <- csv_subida(3)
  ruta_temporal <- NULL

  testServer(srv, {
    session$setInputs(data_mode = "upload", upload_symbol = "MELI",
                      csv_upload = archivo_subido(csv), ingest_upload = 1)
    ruta_temporal <<- session_db()
    expect_true(file.exists(ruta_temporal))

    # close() dispara onSessionEnded, donde vive la limpieza final.
    session$close()
  })

  expect_false(is.null(ruta_temporal))
  expect_false(file.exists(ruta_temporal))
})

test_that("server: el flujo de subida no escribe en la DB local", {
  skip_if(!nzchar(find_python()), "python no disponible")

  db_local <- db_local_fixture()
  antes <- file.info(db_local)[, c("size", "mtime")]
  srv <- server_con(db_local)
  csv <- csv_subida(2)

  testServer(srv, {
    session$setInputs(data_mode = "upload", upload_symbol = "TESTWEB",
                      csv_upload = archivo_subido(csv, "TESTWEB.csv"), ingest_upload = 1)
    expect_equal(symbols_data(), "TESTWEB")
    expect_false(identical(session_db(), db_local))
  })

  despues <- file.info(db_local)[, c("size", "mtime")]
  expect_equal(despues, antes)
  # La DB local conserva su propio símbolo.
  expect_equal(load_symbols(db_local), "LOCAL")
})

test_that("server: un fallo del CLI de Python no deja DB temporal viva", {
  # Server apuntando a un script inexistente: ingest_csv falla sin invocar Python.
  srv <- server_con(db_local_fixture(), ingest = file.path(tempdir(), "no-existe-ingest.py"))
  csv <- csv_subida(2)

  testServer(srv, {
    session$setInputs(data_mode = "upload", upload_symbol = "MELI",
                      csv_upload = archivo_subido(csv), ingest_upload = 1)

    expect_null(session_db())
    expect_match(output$status_ui$html, "Python error")
  })
})
