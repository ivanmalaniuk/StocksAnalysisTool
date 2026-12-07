# Tests de R/metrics.R
# Verifican estadísticas básicas de una sola serie de retornos.
#
# Las definiciones de referencia están en docs/formulas.md.
# Convención usada para varianza/desvío: muestral (denominador N-1), consistente con var()/sd() de R.
# Asimetría/curtosis: momentos centrales con E = promedio (denominador N) y σ_N = sqrt(sum((R-mu)^2)/N).

# Cargamos el código bajo prueba.
source(file.path("..", "..", "R", "metrics.R"))

test_that("media, varianza y desvío muestral con vector simétrico", {
  # R = c(-2, -1, 0, 1, 2), N=5, mu=0
  # Varianza muestral = sum((R-mu)^2)/(N-1) = 10/4 = 2.5
  # Desvío muestral = sqrt(2.5)
  r <- c(-2, -1, 0, 1, 2)

  expect_equal(mean_return(r), 0)
  expect_equal(variance_return(r), 2.5)
  expect_equal(sd_return(r), sqrt(2.5))
})

test_that("asimetría y curtosis con vector simétrico (momentos centrales)", {
  # R = c(-2, -1, 0, 1, 2), mu=0
  # sigma_N = sqrt((4+1+0+1+4)/5) = sqrt(2)
  # asimetría = E[(R-mu)^3] / sigma_N^3 = 0
  # curtosis = E[(R-mu)^4] / sigma_N^4 = ((16+1+0+1+16)/5) / 4 = 6.8/4 = 1.7
  # exceso = 1.7 - 3 = -1.3 (platicúrtica)
  r <- c(-2, -1, 0, 1, 2)

  expect_equal(skewness_return(r), 0)
  expect_equal(kurtosis_return(r), 1.7)
  expect_equal(excess_kurtosis_return(r), -1.3)
  expect_equal(kurtosis_type(excess_kurtosis_return(r)), "platicúrtica")
})

test_that("métricas con vector asimétrico calculado a mano", {
  # R = c(1, 2, 3, 4, 10), N=5, mu=4
  # desvios: -3, -2, -1, 0, 6
  # varianza muestral = (9+4+1+0+36)/(4) = 50/4 = 12.5
  # desvío = sqrt(12.5)
  # sigma_N = sqrt((9+4+1+0+36)/5) = sqrt(10)
  # asimetría = ((-27) + (-8) + (-1) + 0 + 216)/5 / (10*sqrt(10)) = (36) / (50*sqrt(10)) = 0.2276839915? wait
  # Recalculo con cuidado:
  # sum cubes = (-3)^3 + (-2)^3 + (-1)^3 + 0^3 + 6^3 = -27 -8 -1 + 0 + 216 = 180
  # E[cubes] = 180/5 = 36
  # sigma_N^3 = (sqrt(10))^3 = 10*sqrt(10) = 31.6227766
  # skewness = 36/31.6227766 = 1.138419957
  #
  # sum fourth = 81 + 16 + 1 + 0 + 1296 = 1394
  # E[fourth] = 1394/5 = 278.8
  # sigma_N^4 = (sqrt(10))^4 = 100
  # kurtosis = 278.8/100 = 2.788
  # exceso = -0.212 (platicúrtica, |exceso| > 0.1)
  r <- c(1, 2, 3, 4, 10)

  expect_equal(mean_return(r), 4)
  expect_equal(variance_return(r), 12.5)
  expect_equal(sd_return(r), sqrt(12.5))
  expect_equal(skewness_return(r), 1.138419957, tolerance = 1e-8)
  expect_equal(kurtosis_return(r), 2.788, tolerance = 1e-8)
  expect_equal(excess_kurtosis_return(r), -0.212, tolerance = 1e-8)
  expect_equal(kurtosis_type(excess_kurtosis_return(r)), "platicúrtica")
})

test_that("varianza muestral equivale a var poblacional * N/(N-1)", {
  r <- c(1, 2, 3, 4, 10)
  n <- length(r)
  mu <- mean(r)
  var_poblacional <- sum((r - mu)^2) / n

  expect_equal(variance_return(r), var_poblacional * n / (n - 1))
  # También coincide con var() de R (muestral)
  expect_equal(variance_return(r), var(r))
  expect_equal(sd_return(r), sd(r))
})

test_that("con desvío cero asimetría y curtosis son NA con warning", {
  r <- c(5, 5, 5, 5)

  expect_warning(expect_true(is.na(skewness_return(r))))
  expect_warning(expect_true(is.na(kurtosis_return(r))))
  expect_warning(expect_true(is.na(excess_kurtosis_return(r))))
  expect_warning(expect_true(is.na(kurtosis_type(excess_kurtosis_return(r)))))
})

test_that("NA produce error por defecto y se puede omitir explícitamente", {
  r <- c(1, 2, NA, 4)

  expect_error(mean_return(r), "NA")
  expect_error(variance_return(r), "NA")

  expect_equal(mean_return(r, na_rm = TRUE), mean(c(1, 2, 4)))
  expect_equal(variance_return(r, na_rm = TRUE), var(c(1, 2, 4)))
})

test_that("vector muy corto devuelve NA/error controlado donde corresponde", {
  expect_true(is.na(variance_return(c(1))))
  expect_true(is.na(sd_return(c(1))))
  expect_warning(expect_true(is.na(skewness_return(c(1, 2)))))
  expect_warning(expect_true(is.na(kurtosis_return(c(1, 2)))))
})

test_that("caso leptocúrtico armado a mano", {
  # R = c(-10, 0, 0, 0, 0, 0, 0, 0, 0, 10), N=10, mu=0
  # sum squares = 200, sigma_N^2 = 20, sigma_N^4 = 400
  # sum fourth = 20000, E[fourth] = 2000
  # curtosis = 2000/400 = 5 (>3), exceso = 2 (leptocúrtica)
  # asimetría = 0 por simetría
  r <- c(-10, 0, 0, 0, 0, 0, 0, 0, 0, 10)

  expect_equal(mean_return(r), 0)
  expect_equal(skewness_return(r), 0)
  expect_equal(kurtosis_return(r), 5)
  expect_equal(excess_kurtosis_return(r), 2)
  expect_equal(kurtosis_type(excess_kurtosis_return(r)), "leptocúrtica")
})

test_that("moda usa pico de densidad en muestra unimodal", {
  set.seed(42)
  # Muestra unimodal alrededor de 0.01 (retornos pequeños positivos)
  r <- c(rnorm(200, mean = 0.01, sd = 0.001))

  moda <- mode_return(r)

  # La moda estimada debe quedar cerca del centro real (0.01)
  expect_true(is.numeric(moda))
  expect_length(moda, 1)
  expect_true(abs(moda - 0.01) < 0.01)
})

test_that("return_metrics devuelve contrato de salida completo", {
  r <- c(-2, -1, 0, 1, 2)
  m <- return_metrics(r)

  expect_equal(names(m), c(
    "media", "moda", "varianza", "desviacion_estandar",
    "asimetria", "curtosis", "exceso_curtosis", "tipo_curtosis"
  ))
  expect_equal(m$media, 0)
  expect_equal(m$varianza, 2.5)
  expect_equal(m$desviacion_estandar, sqrt(2.5))
  expect_equal(m$asimetria, 0)
  expect_equal(m$curtosis, 1.7)
  expect_equal(m$exceso_curtosis, -1.3)
  expect_equal(m$tipo_curtosis, "platicúrtica")
  expect_true(is.numeric(m$moda))

  etiquetas <- metrics_labels()
  expect_s3_class(etiquetas, "data.frame")
  expect_equal(names(etiquetas), c("nombre", "etiqueta"))
  expect_true(all(m[names(m) != "tipo_curtosis"] |> names() %in% etiquetas$nombre))
  expect_equal(etiquetas$etiqueta[etiquetas$nombre == "media"], "μ")
  expect_equal(etiquetas$etiqueta[etiquetas$nombre == "varianza"], "σ²")
  expect_equal(etiquetas$etiqueta[etiquetas$nombre == "desviacion_estandar"], "σ")
})
