# Tests de la subida de CSV y la SQLite temporal por sesión (issue #10).
#
# Cubren helpers puros, validación del CSV, creación/limpieza de la DB temporal
# y la integración real con scripts/ingest.py (Python) cuando está disponible.

library(DBI)
library(RSQLite)

source(file.path("..", "..", "R", "db.R"))
source(file.path("..", "..", "R", "app_helpers.R"))
source(file.path("..", "..", "R", "upload_helpers.R"))

RUTA_SCRIPT_INGEST <- file.path("..", "..", "scripts", "ingest.py")

# Fixture: CSV mínimo con el formato de Investing.com.
crear_csv_valido <- function(n_filas = 3, columnas = NULL, con_filas = TRUE) {
  if (is.null(columnas)) {
    columnas <- c("Date", "Price", "Open", "High", "Low", "Vol.", "Change %")
  }
  ruta <- tempfile(fileext = ".csv")
  encabezado <- paste0('"', columnas, '"', collapse = ",")
  lineas <- encabezado
  if (con_filas) {
    for (i in seq_len(n_filas)) {
      lineas <- c(lineas, sprintf('"04/%02d/2026","1,85%d.83","1,850.19","1,875.00","1,832.50","360.96K","1.85%%" ', i, i))
    }
  }
  writeLines(lineas, ruta, useBytes = TRUE)
  ruta
}

test_that("clean_symbol normaliza y rechaza símbolos inválidos", {
  expect_equal(clean_symbol(" meli "), "MELI")
  expect_equal(clean_symbol("brk.b"), "BRK.B")
  expect_equal(clean_symbol(""), "")
  expect_equal(clean_symbol(NULL), "")
  expect_equal(clean_symbol("MELI;"), "")
  expect_equal(clean_symbol("MELI LI"), "")
})

test_that("validate_upload_csv acepta un CSV válido", {
  ruta <- crear_csv_valido()
  out <- validate_upload_csv(ruta)

  expect_true(out$ok)
  expect_equal(out$message, "")
})

test_that("validate_upload_csv detecta extensión, archivo vacío y ausente", {
  txt <- tempfile(fileext = ".txt")
  writeLines("hola", txt)

  out_ext <- validate_upload_csv(txt, original_name = "datos.txt")
  expect_false(out_ext$ok)
  expect_match(out_ext$message, "csv", ignore.case = TRUE)

  vacio <- tempfile(fileext = ".csv")
  file.create(vacio)
  out_vacio <- validate_upload_csv(vacio)
  expect_false(out_vacio$ok)
  expect_match(out_vacio$message, "empty", ignore.case = TRUE)

  out_ausente <- validate_upload_csv(file.path(tempdir(), "no-existe-123.csv"))
  expect_false(out_ausente$ok)
})

test_that("validate_upload_csv detecta columnas faltantes y CSV sin filas", {
  # CSV con columnas incompletas pero filas coherentes con su encabezado.
  sin_columnas <- tempfile(fileext = ".csv")
  writeLines(c('"Date","Price"', '"04/01/2026","1.0"'), sin_columnas)
  out_cols <- validate_upload_csv(sin_columnas)
  expect_false(out_cols$ok)
  expect_match(out_cols$message, "Vol\\.")
  expect_match(out_cols$message, "Change %")

  solo_encabezado <- crear_csv_valido(con_filas = FALSE)
  out_filas <- validate_upload_csv(solo_encabezado)
  expect_false(out_filas$ok)
  expect_match(out_filas$message, "data rows", ignore.case = TRUE)
})

test_that("validate_upload_csv respeta el tamaño máximo", {
  ruta <- crear_csv_valido(n_filas = 5)
  out <- validate_upload_csv(ruta, max_bytes = 10)

  expect_false(out$ok)
  expect_match(out$message, "large", ignore.case = TRUE)
})

test_that("validate_upload_csv tolera un BOM UTF-8 en el encabezado", {
  ruta <- tempfile(fileext = ".csv")
  contenido <- paste0(
    '\xef\xbb\xbf"Date","Price","Open","High","Low","Vol.","Change %"\n',
    '"04/17/2026","1,855.83","1,850.19","1,875.00","1,832.50","360.96K","1.85%"\n'
  )
  writeBin(charToRaw(contenido), ruta)

  out <- validate_upload_csv(ruta)
  expect_true(out$ok)
})

test_that("new_session_db crea una ruta temporal distinta por llamada", {
  dir <- tempfile("sesiones")
  dir.create(dir)

  db1 <- new_session_db(dir)
  db2 <- new_session_db(dir)

  expect_false(dirname(db1) == "")
  expect_equal(normalizePath(dirname(db1)), normalizePath(dir))
  expect_true(db1 != db2)
  expect_false(file.exists(db1))
})

test_that("cleanup_session_db borra archivos existentes y tolera NULL", {
  dir <- tempfile("limpieza")
  dir.create(dir)
  db <- new_session_db(dir)
  file.create(db)
  expect_true(file.exists(db))

  expect_true(cleanup_session_db(db))
  expect_false(file.exists(db))

  expect_false(cleanup_session_db(NULL))
  expect_true(cleanup_session_db(db))
})

test_that("ingest_csv integra el CSV en la DB temporal con el CLI real", {
  skip_if(!nzchar(find_python()), "python no disponible")
  ruta_csv <- crear_csv_valido(n_filas = 3)
  db <- new_session_db()

  out <- ingest_csv(ruta_csv, db, "MELI", script_path = RUTA_SCRIPT_INGEST)

  expect_true(out$ok)
  expect_equal(out$status, 0L)
  expect_match(out$output, "OK")

  expect_equal(load_symbols(db), "MELI")
  expect_equal(nrow(load_prices("MELI", db)), 3)
})

test_that("ingest_csv informa un CSV inválido sin escribir datos", {
  skip_if(!nzchar(find_python()), "python no disponible")
  ruta_csv <- tempfile(fileext = ".csv")
  writeLines(c('"Date","Price"', '"04/01/2026","1.0"'), ruta_csv)
  db <- new_session_db()

  out <- ingest_csv(ruta_csv, db, "MELI", script_path = RUTA_SCRIPT_INGEST)

  expect_false(out$ok)
  expect_true(out$status != 0)
  expect_match(out$output, "Error")
  expect_equal(load_symbols(db), character(0))
})

test_that("ingest_csv informa errores del CLI y símbolos inválidos", {
  skip_if(!nzchar(find_python()), "python no disponible")
  ruta_csv <- crear_csv_valido()
  db <- new_session_db()

  out_simbolo <- ingest_csv(ruta_csv, db, "MELI;", script_path = RUTA_SCRIPT_INGEST)
  expect_false(out_simbolo$ok)
  expect_match(out_simbolo$output, "symbol", ignore.case = TRUE)

  # Ruta de DB imposible: el padre es un archivo, no un directorio.
  archivo_padre <- tempfile()
  file.create(archivo_padre)
  out_db <- ingest_csv(ruta_csv, file.path(archivo_padre, "db.db"), "MELI",
                       script_path = RUTA_SCRIPT_INGEST)
  expect_false(out_db$ok)
  expect_true(out_db$status != 0)

  out_python <- ingest_csv(ruta_csv, db, "MELI", script_path = RUTA_SCRIPT_INGEST,
                           python = "python-que-no-existe")
  expect_false(out_python$ok)
})

test_that("la ingesta web no toca la DB local compartida", {
  skip_if(!nzchar(find_python()), "python no disponible")

  # Fixture hermético: una "DB local" temporal con el esquema real y un símbolo.
  # No depende de data/sqlite/stocks.db, que no se commitea, así que el test
  # corre igual en un checkout limpio y dentro del contenedor.
  db_local <- tempfile(fileext = ".db")
  con <- connect_db(db_local)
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
  DBI::dbExecute(con, "INSERT INTO stocks (symbol, name) VALUES (?, ?)",
                 params = list("LOCAL", "LOCAL"))
  disconnect_db(con)

  antes <- file.info(db_local)[, c("size", "mtime")]
  ruta_csv <- crear_csv_valido(n_filas = 2)
  db_temporal <- new_session_db()

  out <- ingest_csv(ruta_csv, db_temporal, "TESTWEB", script_path = RUTA_SCRIPT_INGEST)

  expect_true(out$ok)
  despues <- file.info(db_local)[, c("size", "mtime")]
  expect_equal(despues, antes)
  # La temporal tiene el símbolo nuevo; la local conserva el suyo.
  expect_equal(load_symbols(db_temporal), "TESTWEB")
  expect_equal(load_symbols(db_local), "LOCAL")
})
