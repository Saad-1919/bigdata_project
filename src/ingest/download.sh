#!/usr/bin/env bash
# Download the raw dataset (Bronze) from the World Bank API.
# World Development Indicators, license CC BY 4.0.
# Output: data/raw/<INDICATOR>.csv (one file per indicator) + data/raw/countries.csv
# Usage: bash src/ingest/download.sh [output_dir]
set -euo pipefail

OUT="${1:-data/raw}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

INDICATORS=(
  NY.GDP.PCAP.CD      # GDP per capita (current US$)
  NY.GDP.MKTP.KD.ZG   # GDP growth (annual %)
  SL.UEM.TOTL.ZS      # Unemployment, total (% of labor force)
  SL.UEM.1524.ZS      # Unemployment, youth 15-24 (%)
  FP.CPI.TOTL.ZG      # Inflation, consumer prices (annual %)
  NE.EXP.GNFS.ZS      # Exports of goods and services (% of GDP)
)

mkdir -p "$OUT"
for IND in "${INDICATORS[@]}"; do
  echo "Downloading $IND"
  curl -fsSL --retry 3 -o "$TMP/$IND.zip" \
    "https://api.worldbank.org/v2/en/indicator/$IND?downloadformat=csv"
  unzip -oq "$TMP/$IND.zip" -d "$TMP/$IND"
  # data file: API_<IND>_DS2_...csv
  cp "$TMP/$IND"/API_"$IND"_*.csv "$OUT/$IND.csv"
  # the country table is identical in every zip: keep one copy
  if [ ! -f "$OUT/countries.csv" ]; then
    cp "$TMP/$IND"/Metadata_Country_*.csv "$OUT/countries.csv"
  fi
done

# The project requires 1 MB <= raw size <= 5 MB
TOTAL=$(cat "$OUT"/*.csv | wc -c)
echo "Raw dataset: $(ls "$OUT"/*.csv | wc -l) files, $TOTAL bytes"
if [ "$TOTAL" -lt 1000000 ] || [ "$TOTAL" -gt 5000000 ]; then
  echo "ERROR: raw size out of the 1-5 MB range" >&2
  exit 1
fi
( cd "$OUT" && sha256sum *.csv > SHA256SUMS )
echo "Checksums written to $OUT/SHA256SUMS"
