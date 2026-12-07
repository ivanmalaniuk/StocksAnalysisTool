# Módulo de ingestión: lee un CSV de Investing.com, limpia datos y los guarda en SQLite.
# Se usa como módulo (importable por tests/CLI) y no ejecuta side effects al importarse.

import sqlite3
from pathlib import Path

import pandas as pd

REQUIRED_COLUMNS = ["Date", "Price", "Open", "High", "Low", "Vol.", "Change %"]


def clean_price(value):
    """Convierte precios con coma decimal/sep. de miles a float."""
    value = str(value).replace(",", "").strip()
    if value == "" or value.lower() == "nan":
        raise ValueError("precio vacío")
    return float(value)


def clean_volume(value):
    """Convierte volumen con sufijos K/M a número absoluto."""
    value = str(value).replace(",", "").strip()
    if value == "" or value.lower() == "nan":
        raise ValueError("volumen vacío")
    multiplier = 1
    if value.endswith("K"):
        multiplier = 1_000
        value = value[:-1]
    elif value.endswith("M"):
        multiplier = 1_000_000
        value = value[:-1]
    return float(value) * multiplier


def clean_percentage(value):
    """Convierte porcentaje '15.8%' a proporción 0.158. Vacío/NA => None."""
    if pd.isna(value):
        return None
    value = str(value).replace("%", "").strip()
    if value == "":
        return None
    try:
        return float(value) / 100
    except ValueError:
        return None


def create_tables(conn):
    """Crea las tablas necesarias si no existen."""
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS stocks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            symbol TEXT UNIQUE,
            name TEXT,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
        """
    )

    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS stock_prices (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            stock_id INTEGER,
            date TEXT,
            close REAL,
            open REAL,
            high REAL,
            low REAL,
            volume REAL,
            change_pct REAL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (stock_id) REFERENCES stocks(id),
            UNIQUE(stock_id, date)
        )
        """
    )


def get_or_create_stock(conn, symbol, name=None):
    """Devuelve el id del símbolo; lo crea si no existe."""
    cursor = conn.cursor()
    cursor.execute(
        "INSERT OR IGNORE INTO stocks (symbol, name) VALUES (?, ?)",
        (symbol, name),
    )
    # Si ya existía y ahora recibimos nombre, lo completamos solo si estaba vacío.
    if name is not None:
        cursor.execute(
            "UPDATE stocks SET name = COALESCE(name, ?) WHERE symbol = ?",
            (name, symbol),
        )
    cursor.execute("SELECT id FROM stocks WHERE symbol = ?", (symbol,))
    row = cursor.fetchone()
    if row is None:
        raise RuntimeError(f"no se pudo crear/obtener el símbolo {symbol!r}")
    return row[0]


def parse_csv(csv_path):
    """Lee y limpia el CSV; devuelve DataFrame listo para insertar."""
    csv_path = Path(csv_path)
    if not csv_path.exists():
        raise FileNotFoundError(f"CSV no encontrado: {csv_path}")

    df = pd.read_csv(csv_path)
    missing = [col for col in REQUIRED_COLUMNS if col not in df.columns]
    if missing:
        raise ValueError(f"faltan columnas requeridas: {', '.join(missing)}")
    if df.empty:
        raise ValueError("el CSV está vacío")

    parsed = pd.DataFrame()
    try:
        parsed["date"] = pd.to_datetime(df["Date"], errors="raise").dt.strftime("%Y-%m-%d")
        parsed["close"] = df["Price"].apply(clean_price)
        parsed["open"] = df["Open"].apply(clean_price)
        parsed["high"] = df["High"].apply(clean_price)
        parsed["low"] = df["Low"].apply(clean_price)
        parsed["volume"] = df["Vol."].apply(clean_volume)
        parsed["change_pct"] = df["Change %"].apply(clean_percentage)
    except Exception as exc:
        raise ValueError(f"fila inválida en CSV: {exc}") from exc

    # Evita duplicados dentro del mismo CSV por fecha (mantiene la primera ocurrencia).
    parsed = parsed.drop_duplicates(subset=["date"]).dropna(subset=["date", "close", "open", "high", "low", "volume"])
    if parsed.empty:
        raise ValueError("el CSV no contiene filas válidas")

    return parsed[["date", "close", "open", "high", "low", "volume", "change_pct"]]


def insert_prices(conn, stock_id, df):
    """Inserta filas ignorando conflictos por (stock_id, date). Devuelve filas insertadas."""
    data = df.copy()
    if "close" not in data.columns and "price" in data.columns:
        data = data.rename(columns={"price": "close"})
    required = ["date", "close", "open", "high", "low", "volume", "change_pct"]
    missing = [c for c in required if c not in data.columns]
    if missing:
        raise ValueError(f"faltan columnas para insertar: {', '.join(missing)}")
    rows = [
        (
            stock_id,
            row.date,
            row.close,
            row.open,
            row.high,
            row.low,
            row.volume,
            row.change_pct,
        )
        for row in data.itertuples(index=False)
    ]
    before = conn.total_changes
    conn.executemany(
        """
        INSERT OR IGNORE INTO stock_prices
            (stock_id, date, close, open, high, low, volume, change_pct)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        """,
        rows,
    )
    return conn.total_changes - before


def load_csv_to_db(csv_path, db_path, symbol, name=None):
    """Carga un CSV en la DB SQLite. Es idempotente por (stock_id, date)."""
    if not symbol or not str(symbol).strip():
        raise ValueError("symbol es requerido")
    symbol = str(symbol).strip().upper()

    parsed = parse_csv(csv_path)

    db_path = Path(db_path)
    db_path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(db_path)
    try:
        create_tables(conn)
        stock_id = get_or_create_stock(conn, symbol, name=name)
        inserted = insert_prices(conn, stock_id, parsed)
        conn.commit()
        return inserted
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()
