# app/ui.R
# Define la interfaz de usuario (UI) de la app Shiny.
#
# La UI solo describe estructura/inputs/outputs; la lógica vive en server.R.

ui <- fluidPage(
  titlePanel("Stocks Analysis Tool"),
  sidebarLayout(
    sidebarPanel(
      helpText("Seleccioná un símbolo cargado en la base local (data/sqlite/stocks.db)."),
      selectInput("symbol", "Symbol", choices = character(0)),
      dateRangeInput("date_range", "Date range", start = NULL, end = NULL),
      selectInput("benchmark", "Benchmark (optional)", choices = c("None")),
      tags$hr(),
      helpText("If the database is empty, run the Python ingestion CLI to load a CSV.")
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
