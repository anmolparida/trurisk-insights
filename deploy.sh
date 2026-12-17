#!/usr/bin/env bash
# Deploy the lab workload behind a public LoadBalancer; optionally attach a wildcard IAM role.
#   IMAGE=<registry>/trurisk-lab:1 ./deploy.sh
#   IMAGE=... WITH_IAM=true CLUSTER_NAME=my-eks POLICY=wildcard ./deploy.sh
set -euo pipefail
: "${IMAGE:?export IMAGE}"
export NAMESPACE="${NAMESPACE:-default}"
cd "$(dirname "$0")"

sed -e "s#__IMAGE__#${IMAGE}#" -e "s#__NS__#${NAMESPACE}#" k8s/ai-lab.yaml | kubectl apply -f -
kubectl -n "$NAMESPACE" rollout status deploy/ai-lab --timeout=300s

if [ "${WITH_IAM:-false}" = "true" ]; then ./iam/setup-irsa.sh; fi

echo "Waiting for a public address..."
for _ in $(seq 1 30); do
  ADDR=$(kubectl -n "$NAMESPACE" get svc ai-lab -o jsonpath='{.status.loadBalancer.ingress[0].hostname}{.status.loadBalancer.ingress[0].ip}')
  [ -n "$ADDR" ] && break; sleep 10
done
echo "MCP endpoint: http://${ADDR:-<pending>}/mcp"
