#!/usr/bin/env bash
# Upload the raw files (Bronze) to the Onyxia S3 bucket, unchanged.
# Run on Onyxia, from the repository root, after src/ingest/download.sh:
#   source src/env.sh && bash src/ingest/upload_s3.sh
set -euo pipefail
SRC="${1:-data/raw}"
: "${LAB_BUCKET_NAME:?source src/env.sh first}"
DEST="s3://$LAB_BUCKET_NAME/bronze/worldbank"

aws s3 --profile default cp "$SRC/" "$DEST/" --recursive \
  --exclude "*" --include "*.csv" --include "SHA256SUMS"

echo "--- Bronze content ($(date -u '+%Y-%m-%d %H:%M:%S UTC'), namespace $KUBERNETES_NAMESPACE)"
aws s3 --profile default ls "$DEST/" --human-readable --summarize
