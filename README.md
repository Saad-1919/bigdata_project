# Morocco vs. its income group: a Big Data pipeline on Onyxia

## Authors
- TAII Saad: ingestion, Silver layer (Spark, Iceberg), Kubernetes, cluster runs
- ELANTARI Amine: data quality profiling, Gold layer (Trino SQL), independent verification, results

## Prerequisites
- An Onyxia account with the `vscode-pyspark` service, an S3 bucket and `kubectl` access to your namespace
- Polaris and Trino deployed in the namespace (Iceberg REST catalog)
- `curl`, `unzip`, Python 3, DuckDB CLI

## Dataset
- Name: World Development Indicators (World Bank), 6 indicators + country table (region, income group)
- URL: `https://api.worldbank.org/v2/en/indicator/<CODE>?downloadformat=csv` (codes in [src/ingest/download.sh](src/ingest/download.sh))
- License: CC BY 4.0
- Downloaded: 2026-12-10 (source last updated 2026-11-11); checksums in `src/ingest/SHA256SUMS_2026-12-10`
- Size: 7 CSV files, 1,484,261 bytes (1.48 MB)

## Problem statement
Between 1994 and 2023, did Morocco do better or worse than the median of the World Bank *Lower middle income* countries on growth, unemployment (total and youth), inflation and exports?
The pipeline produces, for each year and indicator, Morocco's value, the group median and the gap between them.

## S3 paths
Bucket: `s3://<namespace>/` (Onyxia, `LAB_BUCKET_NAME = KUBERNETES_NAMESPACE`)
- Raw (Bronze): `s3://<namespace>/bronze/worldbank/` (7 CSV files + `SHA256SUMS`, unchanged)
- Processed (Silver, Iceberg tables in the Polaris catalog, namespace `silver`):
  - `s3://<namespace>/warehouse/silver/indicators/` (`data/` Parquet + `metadata/`): 34,140 rows (country_code, year, indicator_code, value)
  - `s3://<namespace>/warehouse/silver/countries/`: 217 countries (the 48 aggregates removed)
- Processed (Gold): Iceberg tables written by Trino under `s3://<namespace>/warehouse/gold/<table>-<uuid>/`: `gold.group_countries` (47 countries), `gold.group_coverage`, `gold.group_medians` and `gold.morocco_vs_group` (180 rows: 6 indicators x 30 years, 1994-2023). Export: `results/morocco_vs_group.csv`.

## Results
![Morocco vs the median of its income group, 1994-2023](results/morocco_vs_group.png)

Between 1994 and 2023, Morocco compared with the median of the 47 *Lower middle income* countries (Gold table `gold.morocco_vs_group`, export `results/morocco_vs_group.csv`):

| Indicator | Years Morocco did better (of 30) | Mean gap (Morocco - median) |
|---|---|---|
| GDP per capita (current US$) | 30 | +1,301 $ |
| Inflation (%, lower is better) | 30 | -3.96 points |
| Exports (% of GDP) | 19 | +2.92 points |
| GDP growth (%) | 13 | -0.41 point |
| Unemployment (%, lower is better) | 0 | +5.22 points |
| Youth unemployment 15-24 (%, lower is better) | 0 | +9.25 points |

Morocco is richer per head than the median of its group and keeps inflation lower every year, but its unemployment, and above all youth unemployment, is higher every year. Exports overtook the median from 2012 on (42% of GDP against 23% in 2023). Growth stays close to the median.
The result was recomputed independently with DuckDB from the raw files: 180 rows out of 180 identical (`results/verification.md`).

Limits: the group is the World Bank's current classification, applied to all years; a median covers 31 to 47 countries depending on the year and indicator (count kept in the `n_countries` column).

## Reproduction
_To be completed: step-by-step commands and restart procedure._

Repository layout: `src/` code (see [src/README.md](src/README.md) for the tables shared by both parts), `k8s/` Kubernetes manifests, `evidence/` numbered screenshots.
