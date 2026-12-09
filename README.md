# Morocco vs. its income group: a Big Data pipeline on Onyxia

## Authors
- TAII Saad: ingestion, Silver layer (Spark, Iceberg), Kubernetes, cluster runs
- ELANTARI Amine: data quality profiling, Gold layer (Trino SQL), independent verification, results

## Prerequisites
- An Onyxia account with the `vscode-pyspark` service, an S3 bucket and `kubectl` access to your namespace
- Polaris and Trino deployed in the namespace (Iceberg REST catalog)
- `curl`, `unzip`, Python 3, DuckDB CLI

## Dataset
_To be completed: name, URL, license, download date, size._

## Problem statement
Between 1994 and 2023, did Morocco do better or worse than the median of the World Bank *Lower middle income* countries on growth, unemployment (total and youth), inflation and exports?
The pipeline produces, for each year and indicator, Morocco's value, the group median and the gap between them.

## S3 paths
_To be completed: raw (Bronze) and processed (Silver, Gold) prefixes._

## Reproduction
_To be completed: step-by-step commands and restart procedure._

Repository layout: `src/` code (see [src/README.md](src/README.md) for the tables shared by both parts), `k8s/` Kubernetes manifests, `evidence/` numbered screenshots.
