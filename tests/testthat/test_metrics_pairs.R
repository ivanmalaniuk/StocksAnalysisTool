# Tests de métricas de dos series (issue #9): covarianza, beta y Pearson.
# Vectores calculados a mano. Convención muestral N-1, consistente con var()/sd()/cov() de R.

source(file.path("..", "..", "R", "metrics.R"))

test_that("covariance_returns calcula covarianza muestral a mano", {
  # x = c(1,2,3,4), y = c(2,4,6,8)
  # mu_x=2.5, mu_y=5
  # desv_x = (-1.5,-0.5,0.5,1.5), desv_y = (-3,-1,1,3)
  # productos = 4.5+0.5+0.5+4.5 = 10
  # cov muestral = 10/(4-1) = 10/3
  x <- c(1, 2, 3, 4)
  y <- c(2, 4, 6, 8)

  expect_equal(covariance_returns(x, y), 10 / 3)
  expect_equal(covariance_returns(x, y), cov(x, y))
})

test_that("pearson_correlation calcula correlación a mano", {
  x <- c(1, 2, 3, 4)
  y <- c(2, 4, 6, 8)
  # correlación perfecta positiva
  expect_equal(pearson_correlation(x, y), 1)

  y_inv <- c(8, 6, 4, 2)
  expect_equal(pearson_correlation(x, y_inv), -1)

  # Caso a mano no trivial
  # a=c(1,2,3), b=c(1,2,4)
  # cov = ((-1)*(-1.333333)+0*(-0.333333)+1*1.666667)/(2) = (1.333333+0+1.666667)/2 = 1.5
  # sd_a = 1, sd_b = 1.5275252317
  # r = 1.5/1.5275252317 = 0.9819805061
  a <- c(1, 2, 3)
  b <- c(1, 2, 4)
  expect_equal(pearson_correlation(a, b), 0.9819805061, tolerance = 1e-8)
})

test_that("beta calcula cov(activo, benchmark) / var(benchmark)", {
  # benchmark = c(0.01, 0.02, -0.01, 0.03), media = 0.0125
  # desv_b = (-0.0025, 0.0075, -0.0225, 0.0175)
  # var(benchmark) = (0.00000625 + 0.00005625 + 0.00050625 + 0.00030625) / 3 = 0.0002916667
  # activo = c(0.02, 0.03, -0.02, 0.06), media = 0.0225
  # desv_a = (-0.0025, 0.0075, -0.0425, 0.0375)
  # cov = (0.00000625 + 0.00005625 + 0.00095625 + 0.00065625) / 3 = 0.0005583333
  # beta = 0.0005583333 / 0.0002916667 = 1.914285714
  benchmark <- c(0.01, 0.02, -0.01, 0.03)
  activo <- c(0.02, 0.03, -0.02, 0.06)

  expect_equal(beta(activo, benchmark), 1.914285714, tolerance = 1e-8)
  expect_equal(beta(activo, benchmark), cov(activo, benchmark) / var(benchmark))
})

test_that("beta y pearson devuelven NA con warning cuando denominador es cero", {
  benchmark_const <- c(0.01, 0.01, 0.01)
  activo <- c(0.02, 0.03, 0.01)

  expect_warning(expect_true(is.na(beta(activo, benchmark_const))))
  expect_warning(expect_true(is.na(pearson_correlation(activo, benchmark_const))))
  expect_warning(expect_true(is.na(pearson_correlation(benchmark_const, benchmark_const))))
})

test_that("NA por pares se omiten cuando na_rm=TRUE y error por defecto", {
  x <- c(1, 2, NA, 4)
  y <- c(2, 4, 6,  NA)

  expect_error(covariance_returns(x, y), "NA")
  # solo quedan pares completos (1,2) y (2,4)
  expect_equal(covariance_returns(x, y, na_rm = TRUE), cov(c(1, 2), c(2, 4)))
  expect_equal(pearson_correlation(x, y, na_rm = TRUE), 1)
})

test_that("vectores de distinto largo o n insuficiente fallan/controlan", {
  expect_error(covariance_returns(c(1, 2), c(1)), "misma longitud")
  expect_warning(expect_true(is.na(covariance_returns(c(1), c(2)))))
  expect_warning(expect_true(is.na(beta(c(1), c(2)))))
})

test_that("aliases del issue covariance/pearson funcionan", {
  x <- c(1, 2, 3, 4)
  y <- c(2, 4, 6, 8)
  expect_equal(covariance(x, y), covariance_returns(x, y))
  expect_equal(pearson(x, y), pearson_correlation(x, y))
})
