# Tests de la capa de ingestión Python (CSV -> SQLite).
# Usan pytest y bases temporales para no tocar datos reales del proyecto.

import sqlite3
import subprocess
import sys
from pathlib import Path

import pandas as pd
import pytest

from scripts.ingestion.load_csv import (
    clean_percentage,
    clean_price,
    clean_volume,
    create_tables,
    get_or_create_stock,
    insert_prices,
    load_csv_to_db,
)


def test_clean_price():
    assert clean_price("100,000.00") == 100000.00


def test_clean_volume_with_comma():
    assert clean_volume("208,040") == 208040


def test_clean_volume_with_K():
    assert clean_volume("24K") == 24000


def test_clean_volume_with_M():
    assert clean_volume("8M") == 8000000


def test_clean_percentage():
    assert clean_percentage("15.8%") == 0.158


def test_database_pipeline():
    """
    El pipeline de DB funciona sobre una base en memoria (sin archivos reales).
    """
    conn = sqlite3.connect(":memory:")

    create_tables(conn)
    cursor = conn.cursor()

    cursor.execute("SELECT name FROM sqlite_master WHERE type='table';")
    tables = [row[0] for row in cursor.fetchall()]
    assert "stocks" in tables
    assert "stock_prices" in tables

    meli_id = get_or_create_stock(conn, "MELI")
    assert meli_id == 1

    repeated_meli_id = get_or_create_stock(conn, "MELI")
    assert repeated_meli_id == 1

    mock_data = pd.DataFrame([{
        "date": "2026-05-15",
        "price": 1400.0,
        "open": 1390.0,
        "high": 1410.0,
        "low": 1385.0,
        "volume": 25000.0,
        "change_pct": 0.015,
    }])

    insert_prices(conn, meli_id, mock_data)

    cursor.execute("SELECT close, stock_id FROM stock_prices")
    result = cursor.fetchone()

    assert result[0] == 1400.0
    assert result[1] == 1

    conn.close()


def _write_csv(path, rows):
    df = pd.DataFrame(rows)
    df.to_csv(path, index=False)
    return path


def _sample_rows():
    return [
        {
            "Date": "04/17/2026",
            "Price": "1,855.83",
            "Open": "1,850.19",
            "High": "1,875.00",
            "Low": "1,832.50",
            "Vol.": "360.96K",
            "Change %": "1.85%",
        },
        {
            "Date": "04/16/2026",
            "Price": "1,822.13",
            "Open": "1,860.74",
            "High": "1,891.50",
            "Low": "1,808.60",
            "Vol.": "412.60K",
            "Change %": "-2.67%",
        },
    ]


def test_load_csv_to_db_loads_rows(tmp_path):
    csv_path = _write_csv(tmp_path / "meli.csv", _sample_rows())
    db_path = tmp_path / "test.db"

    inserted = load_csv_to_db(csv_path, db_path, "MELI", name="MercadoLibre")

    conn = sqlite3.connect(db_path)
    count = conn.execute("SELECT COUNT(*) FROM stock_prices").fetchone()[0]
    symbol = conn.execute("SELECT symbol, name FROM stocks").fetchone()
    conn.close()

    assert inserted == 2
    assert count == 2
    assert symbol == ("MELI", "MercadoLibre")


def test_load_csv_to_db_is_idempotent(tmp_path):
    csv_path = _write_csv(tmp_path / "meli.csv", _sample_rows())
    db_path = tmp_path / "test.db"

    load_csv_to_db(csv_path, db_path, "MELI")
    load_csv_to_db(csv_path, db_path, "MELI")

    conn = sqlite3.connect(db_path)
    count = conn.execute("SELECT COUNT(*) FROM stock_prices").fetchone()[0]
    conn.close()

    assert count == 2


def test_load_csv_to_db_rejects_missing_column(tmp_path):
    bad_rows = [{"Date": "04/17/2026", "Price": "1,855.83"}]
    csv_path = _write_csv(tmp_path / "bad.csv", bad_rows)
    db_path = tmp_path / "test.db"

    with pytest.raises(ValueError, match="columnas|missing|faltan"):
        load_csv_to_db(csv_path, db_path, "MELI")

    assert not db_path.exists() or sqlite3.connect(db_path).execute(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='stock_prices'"
    ).fetchone() is None


def test_load_csv_to_db_rejects_empty_csv(tmp_path):
    csv_path = tmp_path / "empty.csv"
    csv_path.write_text("Date,Price,Open,High,Low,Vol.,Change %\n", encoding="utf-8")
    db_path = tmp_path / "test.db"

    with pytest.raises(ValueError, match="vac"):
        load_csv_to_db(csv_path, db_path, "MELI")


def test_load_csv_to_db_rejects_missing_file(tmp_path):
    db_path = tmp_path / "test.db"
    with pytest.raises(FileNotFoundError):
        load_csv_to_db(tmp_path / "nope.csv", db_path, "MELI")


def test_cli_loads_csv(tmp_path):
    csv_path = _write_csv(tmp_path / "meli.csv", _sample_rows())
    db_path = tmp_path / "test.db"

    result = subprocess.run(
        [
            sys.executable,
            "scripts/ingest.py",
            "--csv",
            str(csv_path),
            "--db",
            str(db_path),
            "--symbol",
            "MELI",
        ],
        capture_output=True,
        text=True,
        cwd=Path(__file__).resolve().parent.parent,
    )

    assert result.returncode == 0, result.stderr + result.stdout
    conn = sqlite3.connect(db_path)
    count = conn.execute("SELECT COUNT(*) FROM stock_prices").fetchone()[0]
    conn.close()
    assert count == 2


def test_cli_missing_symbol_fails(tmp_path):
    csv_path = _write_csv(tmp_path / "meli.csv", _sample_rows())
    db_path = tmp_path / "test.db"

    result = subprocess.run(
        [sys.executable, "scripts/ingest.py", "--csv", str(csv_path), "--db", str(db_path)],
        capture_output=True,
        text=True,
        cwd=Path(__file__).resolve().parent.parent,
    )

    assert result.returncode == 2


def test_cli_invalid_csv_fails_without_partial_db(tmp_path):
    csv_path = tmp_path / "bad.csv"
    csv_path.write_text("Date,Price\n2024-01-01,100\n", encoding="utf-8")
    db_path = tmp_path / "test.db"

    result = subprocess.run(
        [
            sys.executable,
            "scripts/ingest.py",
            "--csv",
            str(csv_path),
            "--db",
            str(db_path),
            "--symbol",
            "MELI",
        ],
        capture_output=True,
        text=True,
        cwd=Path(__file__).resolve().parent.parent,
    )

    assert result.returncode != 0
    if db_path.exists():
        conn = sqlite3.connect(db_path)
        row = conn.execute(
            "SELECT name FROM sqlite_master WHERE type='table' AND name='stock_prices'"
        ).fetchone()
        if row:
            count = conn.execute("SELECT COUNT(*) FROM stock_prices").fetchone()[0]
            assert count == 0
        conn.close()
