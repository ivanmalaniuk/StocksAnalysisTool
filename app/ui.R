# app/ui.R
# Define la interfaz de usuario (UI) de la app Shiny.
#
# La UI solo describe estructura/inputs/outputs; la lógica vive en server.R.
# Dos fuentes de datos: DB local (modo local) o CSV subido (SQLite temporal).

ui <- fluidPage(
  titlePanel("Stocks Analysis Tool"),
  sidebarLayout(
    sidebarPanel(
      radioButtons("data_mode", "Data source",
                   choices = c("Local DB" = "local", "Upload CSV" = "upload"),
                   selected = "local"),
      conditionalPanel(
        condition = "input.data_mode == 'upload'",
        fileInput("csv_upload", "CSV file (Investing.com)", accept = c(".csv", "text/csv")),
        textInput("upload_symbol", "Symbol", placeholder = "MELI"),
        actionButton("ingest_upload", "Load CSV", class = "btn-primary"),
        helpText("The CSV is loaded into a temporary SQLite database for this session only."),
        tags$hr()
      ),
      conditionalPanel(
        condition = "input.data_mode == 'local'",
        helpText("Seleccioná un símbolo cargado en la base local (data/sqlite/stocks.db)."),
        tags$hr()
      ),
      selectInput("symbol", "Symbol", choices = character(0)),
      dateRangeInput("date_range", "Date range", start = NULL, end = NULL),
      selectInput("benchmark", "Benchmark (optional)", choices = c("None")),
      tags$hr(),
      helpText("Local mode: populate data/sqlite/stocks.db with the Python ingestion CLI.")
    ),
    mainPanel(
      uiOutput("status_ui"),
      fluidRow(
        column(3, wellPanel(strong("Mean"), textOutput("metric_mean"))),
        column(3, wellPanel(strong("Std Dev"), textOutput("metric_sd"))),
        column(3, wellPanel(strong("Variance"), textOutput("metric_var"))),
        column(3, wellPanel(strong("Kurtosis"), textOutput("metric_kurtosis")))
      ),
      fluidRow(
        column(3, wellPanel(strong("Skewness"), textOutput("metric_skewness"))),
        column(3, wellPanel(strong("Mode"), textOutput("metric_mode"))),
        column(3, wellPanel(strong("Beta"), textOutput("metric_beta"))),
        column(3, wellPanel(strong("Pearson"), textOutput("metric_pearson")))
      ),
      tabsetPanel(
        tabPanel("Price", plotOutput("price_plot")),
        tabPanel("Returns distribution", plotOutput("returns_hist_plot")),
        tabPanel("Cumulative returns", plotOutput("cumulative_plot"))
      )
    )
  )
)
