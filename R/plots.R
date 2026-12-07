# R/plots.R
# Funciones puras para generar gráficos con ggplot2.
#
# Cada función recibe datos (data.frame o vector) y devuelve un objeto ggplot.
# No imprimen ni guardan archivos: el llamador decide cómo mostrar/guardar.
# Se usan llamadas explícitas ggplot2:: para evitar efectos secundarios de library().

plot_prices <- function(prices_df) {
  # Gráfico de serie temporal del precio de cierre.
  # Entrada esperada: data.frame con columnas `date` (Date o convertible) y `close` (numérico).
  if (!is.data.frame(prices_df)) {
    stop("`prices_df` debe ser un data.frame con columnas date y close.")
  }
  if (!all(c("date", "close") %in% names(prices_df))) {
    stop("`prices_df` debe contener columnas `date` y `close`.")
  }
  if (nrow(prices_df) < 1) {
    stop("`prices_df` debe tener al menos 1 fila.")
  }
  if (any(is.na(prices_df$date)) || any(is.na(prices_df$close))) {
    stop("`prices_df` no puede contener NA en date/close.")
  }

  # Aseguramos tipo Date para el eje temporal.
  prices_df$date <- as.Date(prices_df$date)
  prices_df <- prices_df[order(prices_df$date), , drop = FALSE]

  # ggplot() define datos y mapeos estéticos (aes). geom_line() dibuja la serie.
  ggplot2::ggplot(prices_df, ggplot2::aes(x = date, y = close)) +
    ggplot2::geom_line(color = "#1f77b4", linewidth = 0.8) +
    ggplot2::labs(
      title = "Close Price Over Time",
      x = "Date",
      y = "Close Price"
    ) +
    ggplot2::theme_minimal()
}

plot_returns_hist <- function(returns) {
  # Histograma + densidad de retornos.
  # Permite visualizar media/moda/asimetría/curtosis (issue #4 + nota #3/#9).
  if (!is.numeric(returns)) {
    stop("`returns` debe ser un vector numérico.")
  }
  returns <- returns[!is.null(returns)]
  if (length(returns) < 2) {
    stop("`returns` debe tener al menos 2 valores.")
  }
  if (any(is.na(returns))) {
    stop("`returns` no puede contener NA.")
  }

  df <- data.frame(returns = as.numeric(returns))

  # Histograma en densidad (aes(y = after_stat(density))) para superponer la curva KDE.
  # geom_density() estima la densidad (misma base conceptual que mode_return).
  ggplot2::ggplot(df, ggplot2::aes(x = returns)) +
    ggplot2::geom_histogram(
      ggplot2::aes(y = ggplot2::after_stat(density)),
      bins = 30,
      fill = "#69b3a2",
      color = "white",
      alpha = 0.7
    ) +
    ggplot2::geom_density(color = "#1f77b4", linewidth = 0.8) +
    ggplot2::labs(
      title = "Returns Distribution",
      x = "Return",
      y = "Density"
    ) +
    ggplot2::theme_minimal()
}

plot_cumulative_returns <- function(returns) {
  # Retorno acumulado a partir de retornos simples:
  #   acumulado_t = prod(1 + R_1..R_t) - 1
  # cumprod() calcula el producto acumulado vectorialmente.
  if (!is.numeric(returns)) {
    stop("`returns` debe ser un vector numérico.")
  }
  if (length(returns) < 1) {
    stop("`returns` debe tener al menos 1 valor.")
  }
  if (any(is.na(returns))) {
    stop("`returns` no puede contener NA.")
  }

  returns <- as.numeric(returns)
  cumulative <- cumprod(1 + returns) - 1
  df <- data.frame(index = seq_along(cumulative), cumulative_return = cumulative)

  ggplot2::ggplot(df, ggplot2::aes(x = index, y = cumulative_return)) +
    ggplot2::geom_line(color = "#2ca02c", linewidth = 0.8) +
    ggplot2::geom_hline(yintercept = 0, linetype = "dashed", color = "grey50") +
    ggplot2::labs(
      title = "Cumulative Returns",
      x = "Period",
      y = "Cumulative Return"
    ) +
    ggplot2::theme_minimal()
}
