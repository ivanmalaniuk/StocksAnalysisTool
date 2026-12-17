# Dockerfile
# Single image with R and Python for the Shiny app (issue #11).
# Build: docker build -t stocks-analysis .
# Run:   docker run -p 3838:3838 stocks-analysis
# The app listens on 0.0.0.0 and reads PORT / DB_PATH from the environment,
# so the same image works locally and on Render.

FROM rocker/r-ver:4.5.3

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PORT=3838 \
    DB_PATH=/app/data/sqlite/stocks.db \
    STOCKS_ANALYSIS_PYTHON=/opt/venv/bin/python

# Python runtime, curl for the health check, and the system libraries the
# R packages link against. The venv is required because Debian marks the
# system interpreter as externally managed.
RUN apt-get update && apt-get install -y --no-install-recommends \
      python3 \
      python3-venv \
      curl \
      libcurl4-openssl-dev \
      libssl-dev \
      libxml2-dev \
      libfontconfig1-dev \
      libfreetype6-dev \
      libpng-dev \
      libtiff5-dev \
      libjpeg-dev \
    && rm -rf /var/lib/apt/lists/*

RUN python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir --upgrade pip

WORKDIR /app

# Python dependencies first: this layer only changes when requirements change.
COPY requirements.txt ./
RUN /opt/venv/bin/pip install --no-cache-dir -r requirements.txt

# R packages from Posit Package Manager (prebuilt binaries for bookworm),
# which avoids compiling ggplot2 and friends from source on every build.
RUN R -q -e "options(repos = c(CRAN = 'https://packagemanager.posit.co/cran/__linux__/bookworm/latest'), HTTPUserAgent = sprintf('R/%s R (%s)', getRversion(), paste(getRversion(), R.version['platform'], R.version['arch'], R.version['os']))); install.packages(c('shiny', 'ggplot2', 'DBI', 'RSQLite', 'testthat'))"

COPY . .

# Local-mode database directory. Web uploads still use a per-session tempfile().
RUN mkdir -p /app/data/sqlite

EXPOSE 3838

HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
  CMD curl -fsS "http://127.0.0.1:${PORT}/" || exit 1

# Shiny must listen on all interfaces so the host can reach the container.
CMD ["R", "-e", "shiny::runApp('app', host = '0.0.0.0', port = as.integer(Sys.getenv('PORT', '3838')))"]
