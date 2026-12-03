# Tests

## Python

Los tests de ingestión usan `pytest` y viven en `tests/test_load_csv.py`.
La base de datos de integración se crea en memoria para no tocar archivos locales.

```bash
python -m pytest tests/ -q
```

## R

Los tests de R usarán `testthat` en `tests/testthat/` y se ejecutarán con:

```bash
Rscript tests/testthat.R
```

Ese runner se crea en el issue #2.
