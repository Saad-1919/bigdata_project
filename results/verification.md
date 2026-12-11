# Independent verification of the Gold result (DuckDB)

**Question.** Does the Gold table computed on the cluster (Spark for Silver, Trino for Gold) give the right numbers?

**Method.** `src/verify/verify_duckdb.sql` starts again from the raw World Bank CSV files, with DuckDB only. It does not read any Silver or Gold table. It applies the same rules in its own code: years 1994-2023, empty cells dropped, the 48 aggregates removed (codes without an income group), the 47 *Lower middle income* countries kept. The median then comes from DuckDB's built-in `median()`, whereas Trino used a `row_number()` window. The script compares the result with the Trino export `results/morocco_vs_group.csv`, row by row.

**Result** (run on 2026-12-11, DuckDB 2.0.1, log in `evidence/06_verification_duckdb.log`):

| Check | Expected | Found |
|---|---|---|
| Rows compared (6 indicators x 30 years) | 180 | 180 |
| Rows found on both sides | 180 | 180 |
| Group median different (tolerance 1e-9) | 0 | 0 |
| Morocco value different | 0 | 0 |
| Number of countries in the median different | 0 | 0 |
| Largest median difference | 0 | 0.0 |

The two pipelines agree on every value. Detail per row: `results/verification.csv`.

**What this does not check.** Both sides use the same raw files and the same definition of the group: the income group is the World Bank's current classification, applied to every year from 1994.
