#!/usr/bin/env python3
# CLI de ingestión: carga un CSV de Investing.com en una base SQLite.
# Uso:
#   python scripts/ingest.py --csv <ruta.csv> --db <ruta.db> --symbol MELI [--name MercadoLibre]

import argparse
import sys
from pathlib import Path

# Permite ejecutar el script directamente desde la raíz del repo.
ROOT = Path(__file__).resolve().parent.parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from scripts.ingestion.load_csv import load_csv_to_db


def build_parser():
    parser = argparse.ArgumentParser(description="Ingesta CSV de Investing.com a SQLite.")
    parser.add_argument("--csv", required=True, help="Ruta al archivo CSV")
    parser.add_argument("--db", required=True, help="Ruta a la base SQLite")
    parser.add_argument("--symbol", required=True, help="Símbolo de la acción (ej: MELI)")
    parser.add_argument("--name", required=False, help="Nombre opcional de la acción")
    return parser


def main(argv=None):
    parser = build_parser()
    args = parser.parse_args(argv)

    try:
        inserted = load_csv_to_db(args.csv, args.db, args.symbol, name=args.name)
    except FileNotFoundError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1
    except ValueError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1
    except OSError as exc:
        print(f"Error: no se pudo escribir/abrir la DB: {exc}", file=sys.stderr)
        return 1
    except Exception as exc:
        print(f"Error inesperado: {exc}", file=sys.stderr)
        return 1

    print(f"OK: {inserted} filas insertadas para {args.symbol.upper()} en {args.db}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
