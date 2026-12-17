#!/usr/bin/env bash
# qualys-totalai-oneclick.sh
# Installs qualys-tc with General sensor + Cluster sensor + Container Runtime Sensor (CRS)
set -euo pipefail

: "${QUALYS_CUSTOMER_ID:?export QUALYS_CUSTOMER_ID}"
: "${QUALYS_ACTIVATION_ID:?export QUALYS_ACTIVATION_ID}"
: "${QUALYS_GATEWAY_URL:?export QUALYS_GATEWAY_URL}"
: "${QUALYS_POD_URL:?export QUALYS_POD_URL}"
: "${CLUSTER_NAME:?export CLUSTER_NAME}"
NS="${NS:-qualys}"
EXTRA_ARGS="${EXTRA_ARGS:-}"   # e.g. runtime flags from Download Sensor

# 1. Detect platform from node providerID
PID=$(kubectl get nodes -o jsonpath='{.items[0].spec.providerID}')
OCP=false
kubectl api-resources --api-group=config.openshift.io 2>/dev/null | grep -q clusterversions && OCP=true

CI=()
if $OCP; then
  CI=(--set global.clusterInfoArgs.cloudProvider=SELF_MANAGED_K8S
      --set global.clusterInfoArgs.SELF_MANAGED_K8S.clusterName="$CLUSTER_NAME"
      --set global.openshift=true
      --set qcsSensor.crio.enabled=true)
elif [[ $PID == aws://* ]]; then
  ARN=$(aws eks describe-cluster --name "$CLUSTER_NAME" --query cluster.arn --output text)
  CI=(--set global.clusterInfoArgs.cloudProvider=AWS
      --set global.clusterInfoArgs.AWS.arn="$ARN")
elif [[ $PID == azure://* ]]; then
  : "${RESOURCE_GROUP:?export RESOURCE_GROUP for AKS}"
  ID=$(az aks show -g "$RESOURCE_GROUP" -n "$CLUSTER_NAME" --query id -o tsv)
  REGION=$(az aks show -g "$RESOURCE_GROUP" -n "$CLUSTER_NAME" --query location -o tsv)
  CI=(--set global.clusterInfoArgs.cloudProvider=AZURE
      --set global.clusterInfoArgs.AZURE.id="$ID"
      --set global.clusterInfoArgs.AZURE.region="$REGION")
elif [[ $PID == gce://* ]]; then
  : "${LOCATION:?export LOCATION (zone or region) for GKE}"
  KRN=$(gcloud container clusters describe "$CLUSTER_NAME" --location "$LOCATION" \
        --format='value(selfLink)' | sed -E 's#^https://[^/]+/v1[^/]*##')
  CI=(--set global.clusterInfoArgs.cloudProvider=GCP
      --set global.clusterInfoArgs.GCP.krn="$KRN")
else
  CI=(--set global.clusterInfoArgs.cloudProvider=SELF_MANAGED_K8S
      --set global.clusterInfoArgs.SELF_MANAGED_K8S.clusterName="$CLUSTER_NAME")
fi
echo "Platform: ${CI[1]#*=}  OpenShift: $OCP"

# 2. Install / upgrade (idempotent)
helm repo add qualys-helm-chart https://qualys.github.io/Qualys-Helm-Charts/ 2>/dev/null || true
helm repo update qualys-helm-chart

helm upgrade --install qualys-tc qualys-helm-chart/qualys-tc \
  -n "$NS" --create-namespace \
  --set global.customerId="$QUALYS_CUSTOMER_ID" \
  --set global.activationId="$QUALYS_ACTIVATION_ID" \
  --set global.gatewayUrl="$QUALYS_GATEWAY_URL" \
  --set global.cmsqagPublicUrl="$QUALYS_POD_URL" \
  --set qcsSensor.enabled=true \
  --set clusterSensor.enabled=true \
  --set runtimeSensor.enabled=true \
  "${CI[@]}" $EXTRA_ARGS

# 3. Wait for rollout
for ds in $(kubectl get ds -n "$NS" -o name); do kubectl rollout status "$ds" -n "$NS" --timeout=300s; done
for d  in $(kubectl get deploy -n "$NS" -o name); do kubectl rollout status "$d" -n "$NS" --timeout=300s; done
kubectl get pods -n "$NS" -o wide
