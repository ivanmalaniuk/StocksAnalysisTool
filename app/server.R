# app/server.R
# Lógica reactiva de la app Shiny.
#
# Lee datos desde SQLite (local o temporal de sesión), calcula retornos/métricas
# y genera plots. Maneja DB vacía, símbolo inexistente y errores de ingestión.
# El flujo de subida nunca escribe en data/sqlite/stocks.db.

server <- function(input, output, session) {

  # DB temporal de la sesión (NULL = modo local).
  session_db <- reactiveVal(NULL)
  # Copia en variable plana: segura para leerla en onSessionEnded,
  # donde ya no hay contexto reactivo.
  session_db_path <- NULL

  # Mensaje del flujo de subida: list(type, text) o NULL.
  upload_message <- reactiveVal(NULL)

  # DB efectiva: la temporal si existe y el modo es upload; si no, la local.
  active_db <- reactive({
    db <- session_db()
    modo <- input$data_mode
    if (identical(modo, "upload") && !is.null(db)) return(db)
    DB_PATH
  })

  symbols_data <- reactive({
    # Lista símbolos disponibles en la DB activa.
    load_symbols(active_db())
  })

  observe({
    # Actualiza el selector de símbolos cuando cambia la DB/fuente.
    syms <- symbols_data()
    if (length(syms) == 0) {
      updateSelectInput(session, "symbol", choices = character(0), selected = character(0))
      updateSelectInput(session, "benchmark", choices = c("None"), selected = "None")
      return()
    }

    selected <- input$symbol
    if (is.null(selected) || is.na(selected) || !(selected %in% syms)) selected <- syms[[1]]
    updateSelectInput(session, "symbol", choices = syms, selected = selected)
    updateSelectInput(session, "benchmark", choices = benchmark_choices(syms, selected), selected = "None")
  })

  observeEvent(input$data_mode, {
    # Al volver al modo local se descarta la DB temporal de la sesión.
    if (identical(input$data_mode, "local")) {
      cleanup_session_db(session_db_path)
      session_db_path <<- NULL
      session_db(NULL)
      upload_message(NULL)
    }
  }, ignoreInit = TRUE)

  observeEvent(input$ingest_upload, {
    # Flujo de subida: validar CSV, ingestar en una SQLite temporal y usarla.
    info <- input$csv_upload
    symbol <- clean_symbol(input$upload_symbol)

    if (is.null(info) || is.null(info$datapath)) {
      upload_message(list(type = "warning", text = "Choose a .csv file first."))
      return()
    }
    if (!nzchar(symbol)) {
      upload_message(list(
        type = "warning",
        text = "Enter a valid symbol (letters, digits, dots or hyphens)."
      ))
      return()
    }

    validation <- validate_upload_csv(info$datapath, original_name = info$name)
    if (!validation$ok) {
      upload_message(list(type = "danger", text = validation$message))
      return()
    }

    db <- new_session_db()
    result <- ingest_csv(
      info$datapath, db, symbol,
      name = info$name,
      script_path = INGEST_SCRIPT
    )

    if (!result$ok) {
      # Si Python falla, se borra la DB temporal y se muestra su error.
      cleanup_session_db(db)
      upload_message(list(type = "danger", text = paste("Python error:", result$output)))
      return()
    }

    cleanup_session_db(session_db_path)
    session_db_path <<- db
    session_db(db)
    upload_message(list(
      type = "success",
      text = sprintf("Loaded %s from %s.", symbol, info$name)
    ))
  })

  # Limpieza al cerrar la sesión: no quedan SQLite temporales.
  session$onSessionEnded(function() {
    if (!is.null(session_db_path)) cleanup_session_db(session_db_path)
  })

  prices_data <- reactive({
    # Carga precios del símbolo seleccionado desde la DB activa.
    req(input$symbol)
    load_prices(input$symbol, active_db())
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
      con <- connect_db(active_db())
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
    msg <- upload_message()
    if (!is.null(msg)) {
      return(tags$div(class = paste("alert", paste0("alert-", msg$type)), msg$text))
    }

    syms <- symbols_data()
    if (length(syms) == 0) {
      texto <- if (identical(input$data_mode, "upload")) {
        "No data yet. Upload a valid Investing.com CSV and a symbol to analyze it."
      } else {
        "No data found in local DB. Load a CSV with: python scripts/ingest.py --csv ... --symbol ..."
      }
      return(tags$div(class = "alert alert-warning", texto))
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
