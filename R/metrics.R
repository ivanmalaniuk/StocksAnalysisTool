# R/metrics.R
# Estadísticos básicos de UNA sola serie de retornos.
#
# Este archivo define funciones puras: reciben un vector numérico de retornos y
# devuelven valores numéricos/listas, sin leer base de datos ni graficar.
#
# Definiciones (fuente de verdad: issue #3 / docs/formulas.md)
# - R: vector de retornos. Por convención del proyecto, retorno simple:
#     R_t = P_t / P_{t-1} - 1 (ver R/returns.R).
# - N: cantidad de observaciones (length de R, o de R sin NA si na_rm = TRUE).
# - mu (media): promedio aritmético. E[·] = suma / N.
#
# Convención importante:
# - Varianza/desvío: MUESTRALES (denominador N-1). Coinciden con var() y sd() de R.
# - Asimetría/curtosis: momentos centrales con promedio (denominador N) y
#   sigma_N = sqrt(sum((R-mu)^2) / N). sigma_N NO es el mismo que sd() de R.

KURTOSIS_TOL <- 0.1
# Tolerancia para clasificar curtosis. Se compara el exceso de curtosis contra
# este umbral para evitar etiquetar como lepto/platicúrtica una diferencia mínima.

validar_retorno <- function(x, na_rm = FALSE, min_n = 1) {
  # Convierte la entrada a vector numérico y valida condiciones básicas.
  # - na_rm: si FALSE (default), cualquier NA produce error explícito.
  #          si TRUE, se eliminan NA antes de calcular.
  # - min_n: cantidad mínima de datos requerida.

  if (!is.numeric(x)) {
    # stop() corta la ejecución con un mensaje claro (error controlado).
    stop("`x` debe ser un vector numérico de retornos.")
  }

  if (isTRUE(na_rm)) {
    # is.na() marca posiciones faltantes; el ! invierte para quedarnos con válidos.
    x <- x[!is.na(x)]
  }

  if (any(is.na(x))) {
    stop("`x` contiene NA. Use na_rm = TRUE para omitirlos de forma explícita.")
  }

  if (length(x) < min_n) {
    # Devolvemos NA en las funciones de métricas cuando no alcanza el mínimo;
    # esta función ayuda a centralizar la limpieza.
    return(structure(numeric(0), insuficiente = TRUE))
  }

  x
}

mean_return <- function(x, na_rm = FALSE) {
  # Media muestral (μ): E[R] = sum(R) / N.
  # mean() de R calcula exactamente este promedio.
  x <- validar_retorno(x, na_rm = na_rm, min_n = 1)
  if (length(x) == 0) return(NA_real_)
  mean(x)
}

variance_return <- function(x, na_rm = FALSE) {
  # Varianza MUESTRAL (σ²): sum((R-mu)^2) / (N-1).
  # Se usa N-1 (corrección de Bessel) porque se estima la media desde la misma muestra.
  # var() de R ya usa N-1 por defecto, por eso es válido usarlo directamente.
  x <- validar_retorno(x, na_rm = na_rm, min_n = 2)
  if (length(x) == 0) return(NA_real_)
  var(x)
}

sd_return <- function(x, na_rm = FALSE) {
  # Desvío estándar muestral (σ): sqrt(varianza_muestral).
  # sd() de R usa N-1, consistente con variance_return().
  x <- validar_retorno(x, na_rm = na_rm, min_n = 2)
  if (length(x) == 0) return(NA_real_)
  sd(x)
}

sigma_n <- function(x) {
  # sigma_N = sqrt(sum((R-mu)^2) / N).
  # Es el desvío con denominador N (poblacional del conjunto observado), usado
  # como normalizador en los momentos centrales de asimetría y curtosis.
  # NO se usa var()/sd() aquí porque esas funciones dividen por N-1.
  n <- length(x)
  mu <- mean(x)
  sqrt(sum((x - mu)^2) / n)
}

skewness_return <- function(x, na_rm = FALSE) {
  # Asimetría (momento central estandarizado de orden 3):
  #   asimetria = E[(R-mu)^3] / sigma_N^3
  # donde E[·] = promedio (divide por N) y sigma_N usa N.
  # Implementación en R base, sin paquetes externos.
  x <- validar_retorno(x, na_rm = na_rm, min_n = 3)
  if (length(x) == 0) {
    warning("Asimetría no definida: se requieren al menos 3 retornos.")
    return(NA_real_)
  }

  s <- sigma_n(x)
  if (is.na(s) || s == 0) {
    # Si no hay dispersión (todos los valores iguales), el denominador es 0 y
    # la asimetría no está definida.
    warning("Asimetría no definida: desvío igual a cero.")
    return(NA_real_)
  }

  mu <- mean(x)
  mean((x - mu)^3) / (s^3)
}

kurtosis_return <- function(x, na_rm = FALSE) {
  # Curtosis (momento central estandarizado de orden 4):
  #   curtosis = E[(R-mu)^4] / sigma_N^4
  # Es la curtosis "cruda": una distribución normal da 3.
  x <- validar_retorno(x, na_rm = na_rm, min_n = 4)
  if (length(x) == 0) {
    warning("Curtosis no definida: se requieren al menos 4 retornos.")
    return(NA_real_)
  }

  s <- sigma_n(x)
  if (is.na(s) || s == 0) {
    warning("Curtosis no definida: desvío igual a cero.")
    return(NA_real_)
  }

  mu <- mean(x)
  mean((x - mu)^4) / (s^4)
}

excess_kurtosis_return <- function(x, na_rm = FALSE) {
  # Exceso de curtosis = curtosis - 3.
  # Se resta 3 para que la normal quede en 0 (referencia más cómoda).
  k <- kurtosis_return(x, na_rm = na_rm)
  if (is.na(k)) return(NA_real_)
  k - 3
}

kurtosis_type <- function(excess_kurtosis, tol = KURTOSIS_TOL) {
  # Clasifica la distribución según el exceso de curtosis.
  # - leptocúrtica: colas más pesadas que la normal (exceso > tol)
  # - platicúrtica: colas más livianas (exceso < -tol)
  # - mesocúrtica: similar a la normal (|exceso| <= tol)
  # `tol` evita clasificar ruido numérico mínimo.
  if (is.na(excess_kurtosis)) return(NA_character_)
  if (excess_kurtosis > tol) return("leptocúrtica")
  if (excess_kurtosis < -tol) return("platicúrtica")
  "mesocúrtica"
}

mode_return <- function(x, na_rm = FALSE) {
  # Moda estadística para retornos continuos: pico de la densidad estimada.
  # density() estima una densidad kernel (KDE) con ancho de banda por defecto de R.
  # d$x son los puntos de la grilla, d$y son las densidades estimadas.
  # which.max() devuelve el índice del máximo (el pico).
  #
  # Nota: en variables continuas la moda es una estimación (depende del bandwidth),
  # no un valor exacto como en datos discretos.
  x <- validar_retorno(x, na_rm = na_rm, min_n = 2)
  if (length(x) == 0) return(NA_real_)
  if (length(unique(x)) == 1) return(x[[1]])

  d <- density(x)
  d$x[which.max(d$y)]
}

metrics_labels <- function() {
  # Tabla de etiquetas para mostrar en UI/reportes.
  # "nombre" coincide con las claves del contrato de salida de return_metrics().
  data.frame(
    nombre = c(
      "media", "moda", "varianza", "desviacion_estandar",
      "asimetria", "curtosis", "exceso_curtosis", "tipo_curtosis"
    ),
    etiqueta = c("μ", "Moda", "σ²", "σ", "Asimetría", "Curtosis", "Exceso curtosis", "Tipo curtosis"),
    stringsAsFactors = FALSE
  )
}

return_metrics <- function(x, na_rm = FALSE) {
  # Contrato de salida para la futura web/UI: una lista nombrada con nombres
  # exactos y estables. Los valores numéricos quedan listos para renderizar.
  exceso <- excess_kurtosis_return(x, na_rm = na_rm)

  list(
    media = mean_return(x, na_rm = na_rm),
    moda = mode_return(x, na_rm = na_rm),
    varianza = variance_return(x, na_rm = na_rm),
    desviacion_estandar = sd_return(x, na_rm = na_rm),
    asimetria = skewness_return(x, na_rm = na_rm),
    curtosis = kurtosis_return(x, na_rm = na_rm),
    exceso_curtosis = exceso,
    tipo_curtosis = kurtosis_type(exceso)
  )
}

# ---------------------------------------------------------------------------
# Métricas de DOS series (issue #9): covarianza, beta y correlación de Pearson.
# Convención: muestral (denominador N-1), consistente con var()/sd()/cov() de R.
# N = cantidad de pares válidos alineados.
# ---------------------------------------------------------------------------

validar_pares <- function(x, y, na_rm = FALSE, min_n = 2) {
  # Valida dos vectores numéricos del mismo largo para métricas de pares.
  # na_rm = FALSE: cualquier NA en x o y produce error (política explícita).
  # na_rm = TRUE: elimina pares donde x o y sea NA (na.omit por pares).
  if (!is.numeric(x) || !is.numeric(y)) {
    stop("`x` e `y` deben ser vectores numéricos.")
  }
  if (length(x) != length(y)) {
    stop("`x` e `y` deben tener la misma longitud.")
  }

  if (isTRUE(na_rm)) {
    # Máscara lógica: TRUE solo donde ambos valores están presentes.
    pares_validos <- !is.na(x) & !is.na(y)
    x <- x[pares_validos]
    y <- y[pares_validos]
  }

  if (any(is.na(x)) || any(is.na(y))) {
    stop("`x` o `y` contienen NA. Use na_rm = TRUE para omitir pares incompletos.")
  }

  if (length(x) < min_n) {
    return(list(x = numeric(0), y = numeric(0), insuficiente = TRUE))
  }

  list(x = x, y = y, insuficiente = FALSE)
}

covariance_returns <- function(x, y, na_rm = FALSE) {
  # Covarianza MUESTRAL:
  #   Cov(X,Y) = sum((X-μx) * (Y-μy)) / (N-1)
  # Usa N-1 por la misma razón que la varianza muestral (corrección de Bessel).
  # cov() de R usa N-1 por defecto; la fórmula queda visible aquí.
  pares <- validar_pares(x, y, na_rm = na_rm, min_n = 2)
  if (isTRUE(pares$insuficiente)) {
    warning("Covarianza no definida: se requieren al menos 2 pares.")
    return(NA_real_)
  }
  x <- pares$x
  y <- pares$y

  n <- length(x)
  mu_x <- mean(x)
  mu_y <- mean(y)
  sum((x - mu_x) * (y - mu_y)) / (n - 1)
}

pearson_correlation <- function(x, y, na_rm = FALSE) {
  # Correlación de Pearson:
  #   r = Cov(X,Y) / (σx * σy)
  # donde Cov y σ usan convención muestral (N-1).
  # El resultado queda en [-1, 1] cuando está definido.
  pares <- validar_pares(x, y, na_rm = na_rm, min_n = 2)
  if (isTRUE(pares$insuficiente)) {
    warning("Correlación de Pearson no definida: se requieren al menos 2 pares.")
    return(NA_real_)
  }
  x <- pares$x
  y <- pares$y

  sd_x <- sd(x) # sd() de R usa N-1
  sd_y <- sd(y)
  if (is.na(sd_x) || is.na(sd_y) || sd_x == 0 || sd_y == 0) {
    warning("Correlación de Pearson no definida: desvío estándar cero.")
    return(NA_real_)
  }

  covariance_returns(x, y, na_rm = FALSE) / (sd_x * sd_y)
}

beta <- function(stock_returns, benchmark_returns, na_rm = FALSE) {
  # Beta del activo respecto al benchmark:
  #   Beta = Cov(R_activo, R_mercado) / Var(R_mercado)
  # Mide sensibilidad del activo al benchmark.
  # Usa la MISMA convención muestral (N-1) en numerador y denominador.
  pares <- validar_pares(stock_returns, benchmark_returns, na_rm = na_rm, min_n = 2)
  if (isTRUE(pares$insuficiente)) {
    warning("Beta no definida: se requieren al menos 2 pares.")
    return(NA_real_)
  }
  stock_returns <- pares$x
  benchmark_returns <- pares$y

  var_benchmark <- var(benchmark_returns) # N-1
  if (is.na(var_benchmark) || var_benchmark == 0) {
    warning("Beta no definida: varianza del benchmark igual a cero.")
    return(NA_real_)
  }

  covariance_returns(stock_returns, benchmark_returns, na_rm = FALSE) / var_benchmark
}

# Alias con nombres del contrato del issue #9.
covariance <- function(x, y, na_rm = FALSE) {
  covariance_returns(x, y, na_rm = na_rm)
}

pearson <- function(x, y, na_rm = FALSE) {
  pearson_correlation(x, y, na_rm = na_rm)
}
