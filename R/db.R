# R/db.R
# Capa de acceso a datos: conecta R con SQLite y lee símbolos/precios.
#
# Usa DBI (interfaz estándar de R para bases de datos) y RSQLite (driver SQLite).
# Las funciones son puras respecto de la lógica de lectura: reciben una conexión/ruta
# y devuelven datos, sin efectos secundarios fuera de abrir/cerrar la conexión.

connect_db <- function(path) {
  # dbConnect() abre una conexión a la base SQLite ubicada en `path`.
  # Devuelve un objeto de conexión S4 (SQLiteConnection) que se pasa a otras funciones.
  DBI::dbConnect(RSQLite::SQLite(), path)
}

disconnect_db <- function(con) {
  # dbDisconnect() cierra la conexión abierta para liberar recursos del sistema.
  # Se llama cuando ya no se necesitan más consultas.
  DBI::dbDisconnect(con)
  invisible(TRUE)
}

list_symbols <- function(con) {
  # dbGetQuery() ejecuta una consulta SQL y devuelve el resultado como data.frame.
  # Traemos solo la columna symbol, ordenada para que el resultado sea estable.
  resultado <- DBI::dbGetQuery(con, "SELECT symbol FROM stocks ORDER BY symbol")

  # Devolvemos un vector de caracteres (la columna), no el data.frame completo.
  resultado$symbol
}

get_prices <- function(con, symbol) {
  # Consulta parametrizada: el `?` se reemplaza por `symbol` de forma segura.
  # DBI arma el binding y evita inyección SQL aunque el símbolo venga de input externo.
  consulta <- "
    SELECT stock_prices.date, stock_prices.close
    FROM stock_prices
    INNER JOIN stocks ON stocks.id = stock_prices.stock_id
    WHERE stocks.symbol = ?
    ORDER BY stock_prices.date ASC
  "
  precios <- DBI::dbGetQuery(con, consulta, params = list(symbol))

  # Símbolo inexistente: devolvemos un data.frame vacío controlado (sin error),
  # con las columnas esperadas para que el código que llama no rompa.
  if (nrow(precios) == 0) {
    return(data.frame(date = as.Date(character()), close = numeric()))
  }

  # SQLite almacena fechas como texto; las convertimos a tipo Date de R.
  # as.Date() interpreta el formato ISO "YYYY-MM-DD" usado por la ingestión Python.
  precios$date <- as.Date(precios$date)

  # Nos aseguramos de devolver solo las columnas pedidas y en el orden esperado.
  precios[, c("date", "close")]
}
