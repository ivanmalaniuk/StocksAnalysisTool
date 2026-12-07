# R/returns.R
# Funciones puras para calcular retornos a partir de precios.
#
# Un "retorno" mide el cambio porcentual de un precio respecto del período anterior.
# Estas funciones no leen DB ni grafican: solo transforman datos de entrada.

extraer_precios_cierre <- function(prices) {
  # Esta función auxiliar acepta dos formas de entrada:
  # 1) un data.frame con columna `close` (y opcionalmente `date`)
  # 2) un vector numérico de precios
  # Devuelve siempre un vector numérico de cierres.

  if (is.data.frame(prices)) {
    # Si hay columna date, ordenamos por fecha ascendente antes de calcular retornos.
    # order() devuelve los índices que ordenan el vector; drop = FALSE preserva el data.frame.
    if ("date" %in% names(prices)) {
      prices <- prices[order(prices$date), , drop = FALSE]
    }

    # Extraemos la columna close como vector numérico.
    return(as.numeric(prices$close))
  }

  as.numeric(prices)
}

simple_returns <- function(prices) {
  # Retorno simple:
  #   R_t = P_t / P_{t-1} - 1
  # Ejemplo: P_{t-1}=100, P_t=110 => R_t = 110/100 - 1 = 0.10 (10%).
  cierre <- extraer_precios_cierre(prices)

  # Con menos de 2 precios no hay ningún par consecutivo para comparar.
  # Devolvemos numeric(0) (vector vacío) como resultado controlado.
  if (length(cierre) < 2) {
    return(numeric(0))
  }

  # Operación vectorizada en R:
  # cierre[-1]                = precios desde el segundo hasta el último (P_t)
  # cierre[-length(cierre)]   = precios desde el primero hasta el anteúltimo (P_{t-1})
  # Al dividir vector contra vector, R calcula cada retorno en una sola pasada.
  cierre[-1] / cierre[-length(cierre)] - 1
}

log_returns <- function(prices) {
  # Retorno logarítmico:
  #   r_t = ln(P_t / P_{t-1})
  # Se incluye como alternativa documentada al retorno simple.
  # log() en R calcula el logaritmo natural (base e).
  cierre <- extraer_precios_cierre(prices)

  if (length(cierre) < 2) {
    return(numeric(0))
  }

  log(cierre[-1] / cierre[-length(cierre)])
}
