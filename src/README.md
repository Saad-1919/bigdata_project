# Source code

| Folder | Part | Owner |
|---|---|---|
| `ingest/` | download the raw files, upload them to S3 (Bronze) | Saad |
| `silver/` | Spark job: clean and reshape, write Iceberg tables | Saad |
| `quality/` | profile the raw files (DuckDB) | Amine |
| `gold/` | Trino SQL answering the problem statement | Amine |
| `verify/` | independent check of a Gold result (DuckDB) | Amine |
| `viz/` | chart of the results | Amine |

## Contract between the two parts

The Silver job writes these Iceberg tables (namespace `silver`). The Gold SQL reads only them.

`silver.indicators`: one row per country, year and indicator, years 1994 to 2023, no aggregate, no empty value. Expected size with the 2026-12-10 download: 34,140 rows.

| Column | Type |
|---|---|
| `country_code` | string (ISO3, e.g. `MAR`) |
| `year` | int |
| `indicator_code` | string (e.g. `NY.GDP.MKTP.KD.ZG`) |
| `value` | double |

`silver.countries`: the 217 real countries only (48 aggregates such as `WLD` removed; the code `INX`, "Not classified", is not in the country table either).

| Column | Type |
|---|---|
| `country_code` | string |
| `country_name` | string |
| `region` | string |
| `income_group` | string (e.g. `Lower middle income`) |

The Gold layer writes `gold.morocco_vs_group`: `year`, `indicator_code`, `morocco_value`, `group_median`, `gap` (Morocco minus median), `n_countries`.
