# Kubernetes commands used

We did not write our own manifests: Polaris and Trino are the deployments of the course (Lab 9 Polaris, Lab 10 Trino), already running in the namespace. These are the commands we ran against them, from the `vscode-pyspark` terminal.

## Before the first run

```bash
kubectl get deploy                      # polaris and trino-coordinator must be READY 1/1
# Polaris client credential for Spark (read by src/env.sh, never committed)
kubectl get secret trino-polaris-oauth -o json \
  | jq -r '"POLARIS_DEV_CREDENTIAL=\"" + (.data.POLARIS_DEV_CREDENTIAL|@base64d) + "\""' \
  > ~/.polaris-credentials.env && chmod 600 ~/.polaris-credentials.env
```

## The namespace quota (4 CPU, 4 GiB, 8 pods)

A rolling restart starts the new pod before stopping the old one, and the quota refused the extra pod. We changed the strategy once, so that a restart stops the old pod first:

```bash
for d in polaris trino-coordinator; do
  kubectl patch deploy $d -p '{"spec":{"strategy":{"rollingUpdate":{"maxSurge":0,"maxUnavailable":1}}}}'
done
```

## Restart when the S3 keys have expired

Onyxia gives temporary S3 keys (about 12 h). Polaris and Trino read them from the `polaris-s3` secret, so when Spark or Trino fails with `403` or "access key ID does not exist", renew the secret with the current keys of the VS Code service and restart both deployments:

```bash
source src/env.sh                       # exports the current AWS_* keys
kubectl create secret generic polaris-s3 \
  --from-literal=AWS_ACCESS_KEY_ID="$AWS_ACCESS_KEY_ID" \
  --from-literal=AWS_SECRET_ACCESS_KEY="$AWS_SECRET_ACCESS_KEY" \
  --from-literal=AWS_SESSION_TOKEN="$AWS_SESSION_TOKEN" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl rollout restart deploy/polaris deploy/trino-coordinator
kubectl rollout status deploy/polaris --timeout=300s
kubectl rollout status deploy/trino-coordinator --timeout=300s
```

Then rerun the step that failed (see the Reproduction section of the main README). The Iceberg tables are on S3, so nothing is lost when Polaris or Trino restarts.
