# Morocco vs. its income group: a Big Data pipeline on Onyxia

## Authors
TAII Saad (ingestion, Silver with Spark, Kubernetes, cluster runs) · ELANTARI Amine (quality profile, Gold with Trino SQL, DuckDB verification, chart)

## Prerequisites
Onyxia `vscode-pyspark` service with its S3 bucket and `kubectl` access to the namespace; Polaris and Trino deployed in it (course labs 9 and 10); `curl`, `unzip`, `jq`, Python 3 with `matplotlib`, DuckDB CLI.

## Dataset
World Development Indicators (World Bank): 6 indicators + the country table (region, income group). URL `https://api.worldbank.org/v2/en/indicator/<CODE>?downloadformat=csv` (codes in [src/ingest/download.sh](src/ingest/download.sh)), license CC BY 4.0, downloaded 2026-12-10, 7 CSV files, 1,484,261 bytes (1.48 MB), checksums in `src/ingest/SHA256SUMS_2026-12-10`.

## Problem statement
Between 1994 and 2023, did Morocco do better or worse than the median of the World Bank *Lower middle income* countries on GDP per capita, growth, unemployment (total and youth), inflation and exports? The pipeline produces, for each year and indicator, Morocco's value, the group median and the gap between them. Results: [results/README.md](results/README.md).

## S3 paths
Bucket `s3://<namespace>/` (`LAB_BUCKET_NAME = KUBERNETES_NAMESPACE`, ours: `user-s-taii-ece`)

- Raw (Bronze): `bronze/worldbank/` (7 CSV + `SHA256SUMS`, unchanged)
- Processed (Silver, Iceberg, Polaris namespace `silver`): `warehouse/silver/indicators/` (34,140 rows), `warehouse/silver/countries/` (217 countries)
- Processed (Gold, Iceberg written by Trino): `warehouse/gold/<table>-<uuid>/` for `group_countries`, `group_coverage`, `group_medians`, `morocco_vs_group` (180 rows); export `results/morocco_vs_group.csv`

## Reproduction
In the `vscode-pyspark` terminal. Each step can be rerun alone: raw files are never modified, tables are replaced (`CREATE OR REPLACE`, Polaris refuses `DROP TABLE`).
```bash
git clone https://github.com/Saad-1919/bigdata_project.git && cd bigdata_project
source src/env.sh                        # S3 keys, bucket, Polaris credential (first run: k8s/README.md)
bash src/ingest/download.sh              # 1. raw files -> data/raw/ (size checked: 1-5 MB)
(cd data/raw && sha256sum -c ../../src/ingest/SHA256SUMS_2026-12-10)  # if the source changed, use our copy:
#  aws s3 cp s3://$LAB_BUCKET_NAME/bronze/worldbank/ data/raw/ --recursive
bash src/ingest/upload_s3.sh             # 2. Bronze on S3
duckdb < src/quality/profile_bronze.sql  # 3. quality profile -> results/quality_report.csv
python src/silver/silver_job.py          # 4. Silver: Spark -> Iceberg (34,140 rows, 217 countries)
for f in 01_country_groups 02_group_medians 03_morocco_vs_group; do  # 5. Gold: checks 47 / 180 / 0
  kubectl exec -i deploy/trino-coordinator -- trino --catalog lakehouse --output-format ALIGNED < src/gold/$f.sql
done
kubectl exec deploy/trino-coordinator -- trino --catalog lakehouse --output-format CSV_HEADER --execute \
  'SELECT year, indicator_code, morocco_value, group_median, gap, n_countries FROM gold.morocco_vs_group ORDER BY indicator_code, year' \
  > results/morocco_vs_group.csv         # 6. export
duckdb < src/verify/verify_duckdb.sql    # 7. independent check: 180 / 180 / 0 / 0.0
python src/viz/plot_results.py           # 8. chart -> results/morocco_vs_group.png
```
**Restart.** A `403` in Spark or Trino means the S3 keys (valid about 12 h) expired: `source src/env.sh`, renew the `polaris-s3` secret and restart Polaris and Trino ([k8s/README.md](k8s/README.md)), then rerun the failed step. Our logs and screenshots: `evidence/`.
