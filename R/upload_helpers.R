# R/upload_helpers.R
# Helpers de la subida de CSV y la SQLite temporal por sesión (issue #10).
#
# El flujo web nunca escribe en la DB local compartida: valida el CSV, crea una
# base temporal con tempfile() y la llena invocando el CLI de Python con system2()
# (argumentos vectoriales, sin shell). Estas funciones no dependen de Shiny.

# Columnas mínimas que exige scripts/ingestion/load_csv.py.
REQUIRED_CSV_COLUMNS <- c("Date", "Price", "Open", "High", "Low", "Vol.", "Change %")

# Límite de tamaño del CSV subido (10 MB).
MAX_CSV_BYTES <- 10L * 1024L * 1024L

clean_symbol <- function(symbol) {
  # Normaliza el símbolo del usuario: trim, sin caracteres raros, en mayúsculas.
  # Devuelve "" cuando el símbolo no es usable (el llamador muestra el error).
  if (is.null(symbol) || length(symbol) == 0) return("")

  value <- trimws(as.character(symbol[1]))
  if (is.na(value) || !nzchar(value)) return("")
  if (!grepl("^[A-Za-z0-9.-]+$", value)) return("")

  toupper(value)
}

validate_upload_csv <- function(path, original_name = NULL, max_bytes = MAX_CSV_BYTES) {
  # Valida el CSV subido antes de invocar Python.
  # Devuelve una lista `list(ok, message)`; `message` está vacío cuando ok = TRUE.
  fail <- function(message) list(ok = FALSE, message = message)

  if (is.null(path) || length(path) == 0 || is.na(path[1]) || !nzchar(path[1])) {
    return(fail("No file selected. Choose a .csv file."))
  }
  path <- path[1]
  if (!file.exists(path)) return(fail("Uploaded file was not found. Try again."))

  # fileInput crea la ruta temporal sin la extensión original: por eso se valida
  # contra `original_name` cuando está disponible.
  nombre <- if (is.null(original_name) || is.na(original_name[1]) || !nzchar(original_name[1])) {
    basename(path)
  } else {
    original_name[1]
  }
  if (tolower(tools::file_ext(nombre)) != "csv") {
    return(fail("File must have a .csv extension."))
  }

  info <- file.info(path)
  if (is.na(info$size) || info$size == 0) return(fail("File is empty."))
  if (info$size > max_bytes) {
    return(fail(sprintf(
      "File is too large: %.1f MB (limit %.1f MB).",
      info$size / 1048576,
      max_bytes / 1048576
    )))
  }

  # read.csv() lee encabezado y filas; con check.names = FALSE conserva
  # nombres como "Change %" sin transformarlos.
  parsed <- tryCatch(
    utils::read.csv(path, check.names = FALSE, stringsAsFactors = FALSE),
    error = function(e) e
  )
  if (inherits(parsed, "error")) {
    return(fail(paste("Could not read CSV:", conditionMessage(parsed))))
  }

  missing <- setdiff(REQUIRED_CSV_COLUMNS, names(parsed))
  if (length(missing) > 0) {
    return(fail(sprintf("Missing required columns: %s.", paste(missing, collapse = ", "))))
  }
  if (nrow(parsed) < 1) return(fail("CSV has no data rows."))

  list(ok = TRUE, message = "")
}

new_session_db <- function(dir = tempdir()) {
  # Arma una ruta de SQLite temporal para la sesión. No crea el archivo:
  # lo crea el CLI de Python al ingestar.
  if (!dir.exists(dir)) dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  tempfile(pattern = "session_", tmpdir = dir, fileext = ".db")
}

cleanup_session_db <- function(path) {
  # Borra la DB temporal de la sesión. Tolera NULL/rutas vacías.
  # Devuelve TRUE si la ruta ya no existe (o nunca existió).
  if (is.null(path) || length(path) == 0 || is.na(path[1]) || !nzchar(path[1])) {
    return(invisible(FALSE))
  }
  path <- path[1]
  if (file.exists(path)) unlink(path, force = TRUE)
  invisible(!file.exists(path))
}

find_python <- function() {
  # Busca un intérprete de Python disponible (permite override por entorno).
  candidates <- c(Sys.getenv("STOCKS_ANALYSIS_PYTHON", unset = ""), "python3", "python")
  for (candidate in candidates) {
    if (!nzchar(candidate)) next
    resolved <- Sys.which(candidate)
    if (nzchar(resolved)) return(unname(resolved))
  }
  ""
}

ingest_csv <- function(csv_path, db_path, symbol, name = NULL,
                       script_path, python = find_python(), timeout = 120) {
  # Ingesta el CSV en `db_path` usando el CLI de Python.
  # system2() recibe el ejecutable y un vector de argumentos: no hay shell,
  # así que rutas con espacios o caracteres especiales no se interpretan.
  # Devuelve list(ok, status, output) donde output incluye stdout + stderr.
  symbol <- clean_symbol(symbol)
  if (!nzchar(symbol)) {
    return(list(
      ok = FALSE,
      status = 1L,
      output = "Invalid symbol: use letters, digits, dots or hyphens."
    ))
  }
  if (!nzchar(python)) {
    return(list(ok = FALSE, status = 127L, output = "Python interpreter not found."))
  }
  if (is.null(script_path) || length(script_path) == 0 || !file.exists(script_path)) {
    return(list(
      ok = FALSE,
      status = 127L,
      output = sprintf("Ingestion script not found: %s", paste(script_path, collapse = ""))
    ))
  }

  args <- c(script_path, "--csv", csv_path, "--db", db_path, "--symbol", symbol)
  if (!is.null(name) && length(name) > 0 && !is.na(name[1]) && nzchar(name[1])) {
    args <- c(args, "--name", name[1])
  }

  # system2() con stdout = TRUE y stderr = TRUE captura ambas salidas juntas y
  # deja el código de salida en el atributo "status".
  output <- tryCatch(
    suppressWarnings(system2(python, args, stdout = TRUE, stderr = TRUE, timeout = timeout)),
    error = function(e) structure(conditionMessage(e), status = 127L)
  )

  status <- attr(output, "status")
  if (is.null(status)) status <- 0L

  list(
    ok = status == 0L,
    status = as.integer(status),
    output = paste(output, collapse = "\n")
  )
}
