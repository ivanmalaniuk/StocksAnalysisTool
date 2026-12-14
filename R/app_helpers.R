# R/app_helpers.R
# Helpers puros para la app Shiny.
#
# Estas funciones no dependen de Shiny; reciben datos (o una ruta de SQLite) y
# devuelven valores/listas. Eso permite testearlas con testthat sin levantar la app.

available_symbols <- function(symbols) {
  # Normaliza la lista de símbolos para el selector.
  # Si no hay símbolos (DB vacía), devuelve character(0) de forma controlada.
  if (is.null(symbols) || length(symbols) == 0) return(character(0))
  symbols <- as.character(symbols)
  symbols[!is.na(symbols) & nzchar(symbols)]
}

as_optional_date <- function(value) {
  # Convierte un límite de fecha opcional a Date.
  # Devuelve as.Date(NA) cuando el valor no es usable (NULL, NA, ""),
  # así quien llama distingue "sin límite" de "límite válido".
  if (is.null(value) || length(value) == 0) return(as.Date(NA))

  # `value[1]` conserva la clase Date; `value[[1]]` la perdería.
  first <- value[1]
  if (is.na(first)) return(as.Date(NA))
  if (inherits(first, "Date")) return(first)

  texto <- as.character(first)
  if (!nzchar(texto)) return(as.Date(NA))

  as.Date(texto)
}

filter_prices_by_date <- function(prices_df, from = NULL, to = NULL) {
  # Filtra un data.frame de precios por rango de fechas (inclusive).
  # Espera columnas `date` y `close`. No modifica la DB ni hace I/O.
  if (!is.data.frame(prices_df) || nrow(prices_df) == 0) {
    return(data.frame(date = as.Date(character()), close = numeric()))
  }

  from_date <- as_optional_date(from)
  to_date <- as_optional_date(to)

  out <- prices_df
  out$date <- as.Date(out$date)
  out <- out[order(out$date), , drop = FALSE]

  if (!is.na(from_date)) {
    out <- out[out$date >= from_date, , drop = FALSE]
  }
  if (!is.na(to_date)) {
    out <- out[out$date <= to_date, , drop = FALSE]
  }

  out[, c("date", "close"), drop = FALSE]
}

filter_aligned_returns <- function(aligned_df, from = NULL, to = NULL) {
  # Filtra pares alineados (stock/benchmark) por fecha, inclusive.
  # Conserva todas las columnas: el benchmark debe mirar el mismo rango que el símbolo.
  if (!is.data.frame(aligned_df) || nrow(aligned_df) == 0) return(aligned_df)

  from_date <- as_optional_date(from)
  to_date <- as_optional_date(to)

  out <- aligned_df
  out$date <- as.Date(out$date)
  out <- out[order(out$date), , drop = FALSE]

  if (!is.na(from_date)) {
    out <- out[out$date >= from_date, , drop = FALSE]
  }
  if (!is.na(to_date)) {
    out <- out[out$date <= to_date, , drop = FALSE]
  }

  out
}

benchmark_choices <- function(symbols, selected_symbol) {
  # Construye opciones de benchmark: "None" + símbolos distintos al seleccionado.
  # Si solo hay un símbolo, solo queda "None" (benchmark opcional).
  symbols <- available_symbols(symbols)
  if (length(symbols) == 0) return(c("None"))

  selected_symbol <- if (is.null(selected_symbol)) "" else as.character(selected_symbol)
  choices <- symbols[symbols != selected_symbol]
  c("None", choices)
}

format_metric <- function(value, digits = 4) {
  # Formatea métricas para mostrar en UI sin romper por NA/tipos.
  if (is.null(value) || length(value) == 0) return("N/A")
  if (is.character(value)) return(value)
  if (is.numeric(value)) {
    if (is.na(value) || is.nan(value) || is.infinite(value)) return("N/A")
    return(formatC(value, digits = digits, format = "fg", flag = "#"))
  }
  as.character(value)
}

safe_metric_value <- function(metrics, name) {
  # Extrae una métrica por nombre desde la lista de return_metrics().
  # Si no existe, devuelve NA para mostrar "N/A" en la UI.
  if (is.null(metrics) || !is.list(metrics) || is.null(metrics[[name]])) return(NA)
  metrics[[name]]
}

load_symbols <- function(path) {
  # Lee los símbolos disponibles en la DB indicada.
  # Devuelve character(0) ante archivo ausente, error de SQLite o esquema faltante,
  # para que la UI muestre un mensaje en vez de crashear.
  if (!file.exists(path)) return(character(0))

  con <- NULL
  symbols <- character(0)
  tryCatch({
    con <- connect_db(path)
    symbols <- available_symbols(list_symbols(con))
  }, error = function(e) {
    symbols <<- character(0)
  }, finally = {
    # Cerramos la conexión si llegó a abrirse.
    if (!is.null(con)) try(disconnect_db(con), silent = TRUE)
  })
  symbols
}

load_prices <- function(symbol, path) {
  # Lee los precios de un símbolo desde la DB indicada.
  # Devuelve un data.frame vacío controlado ante símbolo inexistente o error.
  empty <- data.frame(date = as.Date(character()), close = numeric())
  if (!file.exists(path) || is.null(symbol) || is.na(symbol[1]) || !nzchar(symbol[1])) return(empty)

  con <- NULL
  prices <- empty
  tryCatch({
    con <- connect_db(path)
    prices <- get_prices(con, symbol)
  }, error = function(e) {
    prices <<- empty
  }, finally = {
    if (!is.null(con)) try(disconnect_db(con), silent = TRUE)
  })
  prices
}
