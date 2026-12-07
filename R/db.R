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

aligned_returns <- function(con, stock_symbol, benchmark_symbol) {
  # Alinea dos series por fecha usando INNER JOIN (intersección).
  # Solo devuelve fechas presentes en AMBOS símbolos.
  # No se rellena con 0 ni se imputan fechas faltantes.
  #
  # Devuelve un data.frame con columnas:
  # - date: fecha común (Date)
  # - stock_close / benchmark_close: cierres alineados
  # - stock_return / benchmark_return: retornos simples calculados sobre esos cierres alineados
  #
  # Los retornos se calculan DESPUÉS de alinear por fecha (y ordenar ascendente),
  # usando la convención del proyecto: R_t = P_t / P_{t-1} - 1.
  consulta <- "
    SELECT p_stock.date AS date,
           p_stock.close AS stock_close,
           p_bench.close AS benchmark_close
    FROM stock_prices p_stock
    INNER JOIN stocks s_stock ON s_stock.id = p_stock.stock_id
    INNER JOIN stock_prices p_bench ON p_bench.date = p_stock.date
    INNER JOIN stocks s_bench ON s_bench.id = p_bench.stock_id
    WHERE s_stock.symbol = ?
      AND s_bench.symbol = ?
    ORDER BY p_stock.date ASC
  "

  aligned <- DBI::dbGetQuery(con, consulta, params = list(stock_symbol, benchmark_symbol))

  if (nrow(aligned) == 0) {
    return(data.frame(
      date = as.Date(character()),
      stock_close = numeric(),
      benchmark_close = numeric(),
      stock_return = numeric(),
      benchmark_return = numeric()
    ))
  }

  aligned$date <- as.Date(aligned$date)
  aligned <- aligned[order(aligned$date), , drop = FALSE]

  # Retornos simples sobre cierres ya alineados. length = nrow(aligned) - 1
  stock_ret <- if (nrow(aligned) < 2) numeric(0) else aligned$stock_close[-1] / aligned$stock_close[-nrow(aligned)] - 1
  bench_ret <- if (nrow(aligned) < 2) numeric(0) else aligned$benchmark_close[-1] / aligned$benchmark_close[-nrow(aligned)] - 1

  # La fila 1 no tiene retorno previo; se exponen retornos desde la fila 2.
  data.frame(
    date = aligned$date[-1],
    stock_close = aligned$stock_close[-1],
    benchmark_close = aligned$benchmark_close[-1],
    stock_return = stock_ret,
    benchmark_return = bench_ret
  )
}
