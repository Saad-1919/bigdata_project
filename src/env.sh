# Environment of the Onyxia vscode-pyspark service, sourced by every step:
#   source src/env.sh
# Same variables as the course labs (S3 and Polaris). No secret is stored here:
# S3 keys come from the Onyxia AWS profile, Polaris credentials from ~/.polaris-credentials.env.
eval "$(aws configure export-credentials --profile default --format env)"
export LAB_BUCKET_NAME="$KUBERNETES_NAMESPACE"
export AWS_REGION="${AWS_REGION:-us-east-1}"
export POLARIS_URI="${POLARIS_URI:-http://polaris:8181}"
export POLARIS_CATALOG="$LAB_BUCKET_NAME"
if [ -f /home/onyxia/.polaris-credentials.env ]; then
  set -a; . /home/onyxia/.polaris-credentials.env; set +a
fi
export BRONZE_PREFIX="s3://$LAB_BUCKET_NAME/bronze/worldbank"
echo "namespace=$KUBERNETES_NAMESPACE bucket=$LAB_BUCKET_NAME bronze=$BRONZE_PREFIX"
