# app/server.R
# Lógica reactiva de la app Shiny.
#
# Lee datos desde SQLite local, calcula retornos/métricas y genera plots.
# Maneja casos de DB vacía o símbolo inexistente sin crashear.

server <- function(input, output, session) {

  symbols_data <- reactive({
    # Lista símbolos disponibles en la DB local.
    load_symbols(DB_PATH)
  })

  observe({
    # Actualiza el selector de símbolos cuando cambia la DB/disponibilidad.
    syms <- symbols_data()
    if (length(syms) == 0) {
      updateSelectInput(session, "symbol", choices = character(0), selected = character(0))
      updateSelectInput(session, "benchmark", choices = c("None"), selected = "None")
      return()
    }

    selected <- input$symbol
    if (is.null(selected) || !(selected %in% syms)) selected <- syms[[1]]
    updateSelectInput(session, "symbol", choices = syms, selected = selected)
    updateSelectInput(session, "benchmark", choices = benchmark_choices(syms, selected), selected = "None")
  })

  prices_data <- reactive({
    # Carga precios del símbolo seleccionado.
    req(input$symbol)
    load_prices(input$symbol, DB_PATH)
  })

  observe({
    # Ajusta rango de fechas al símbolo cargado.
    prices <- prices_data()
    if (nrow(prices) == 0) return()
    min_date <- min(prices$date, na.rm = TRUE)
    max_date <- max(prices$date, na.rm = TRUE)
    updateDateRangeInput(session, "date_range", start = min_date, end = max_date,
                         min = min_date, max = max_date)
  })

  selected_range <- reactive({
    # `dateRangeInput` entrega un vector Date de largo 2.
    # Usamos `[1]`/`[2]` (no `[[1]]`) para conservar la clase Date.
    rango <- input$date_range
    if (length(rango) != 2) return(list(from = NULL, to = NULL))
    list(from = rango[1], to = rango[2])
  })

  filtered_prices <- reactive({
    prices <- prices_data()
    if (nrow(prices) == 0) return(prices)
    rango <- selected_range()
    filter_prices_by_date(prices, from = rango$from, to = rango$to)
  })

  returns_data <- reactive({
    prices <- filtered_prices()
    if (nrow(prices) < 2) return(numeric(0))
    simple_returns(prices)
  })

  metrics_data <- reactive({
    r <- returns_data()
    if (length(r) < 2) return(NULL)
    # return_metrics() calcula métricas de una sola serie (issue #3).
    return_metrics(r)
  })

  benchmark_metrics <- reactive({
    # Benchmark opcional (issue #9): solo si hay benchmark seleccionado.
    sym <- input$symbol
    bench <- input$benchmark
    empty <- list(beta = NA_real_, pearson = NA_real_)
    if (is.null(sym) || is.na(sym) || is.null(bench) || is.na(bench) ||
        !nzchar(bench) || bench == "None" || bench == sym) {
      return(empty)
    }

    rango <- selected_range()
    con <- NULL
    out <- empty
    tryCatch({
      con <- connect_db(DB_PATH)
      aligned <- aligned_returns(con, sym, bench)
      # El benchmark respeta el mismo rango de fechas que el símbolo.
      aligned <- filter_aligned_returns(aligned, from = rango$from, to = rango$to)
      if (nrow(aligned) >= 2) {
        sr <- aligned$stock_return
        br <- aligned$benchmark_return
        out$beta <- beta(sr, br, na_rm = TRUE)
        out$pearson <- pearson_correlation(sr, br, na_rm = TRUE)
      }
    }, error = function(e) {
      out <<- empty
    }, finally = {
      if (!is.null(con)) try(disconnect_db(con), silent = TRUE)
    })
    out
  })

  output$status_ui <- renderUI({
    syms <- symbols_data()
    if (length(syms) == 0) {
      return(tags$div(class = "alert alert-warning",
        "No data found in local DB. Load a CSV with: python scripts/ingest.py --csv ... --symbol ..."))
    }
    prices <- filtered_prices()
    if (is.null(input$symbol) || !nzchar(input$symbol)) {
      return(tags$div(class = "alert alert-info", "Select a symbol."))
    }
    if (nrow(prices) == 0) {
      return(tags$div(class = "alert alert-warning", "No prices found for the selected symbol/date range."))
    }
    if (nrow(prices) < 2) {
      return(tags$div(class = "alert alert-warning", "At least 2 price points are required to compute returns."))
    }
    NULL
  })

  output$metric_mean <- renderText({ format_metric(safe_metric_value(metrics_data(), "media")) })
  output$metric_sd <- renderText({ format_metric(safe_metric_value(metrics_data(), "desviacion_estandar")) })
  output$metric_var <- renderText({ format_metric(safe_metric_value(metrics_data(), "varianza")) })
  output$metric_kurtosis <- renderText({
    m <- metrics_data()
    if (is.null(m)) return("N/A")
    paste(format_metric(m$exceso_curtosis), "(", m$tipo_curtosis, ")")
  })
  output$metric_skewness <- renderText({ format_metric(safe_metric_value(metrics_data(), "asimetria")) })
  output$metric_mode <- renderText({ format_metric(safe_metric_value(metrics_data(), "moda")) })
  output$metric_beta <- renderText({ format_metric(benchmark_metrics()$beta) })
  output$metric_pearson <- renderText({ format_metric(benchmark_metrics()$pearson) })

  output$price_plot <- renderPlot({
    prices <- filtered_prices()
    validate(need(nrow(prices) >= 1, "No price data to plot."))
    plot_prices(prices)
  })

  output$returns_hist_plot <- renderPlot({
    r <- returns_data()
    validate(need(length(r) >= 2, "Need at least 2 returns to plot distribution."))
    plot_returns_hist(r)
  })

  output$cumulative_plot <- renderPlot({
    r <- returns_data()
    validate(need(length(r) >= 1, "Need at least 1 return to plot cumulative returns."))
    plot_cumulative_returns(r)
  })
}
