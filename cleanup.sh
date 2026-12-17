#!/usr/bin/env bash
# Remove the lab: workload, public LoadBalancer, service account, IAM role and lab policies.
# Deletes only the ai-lab objects, never the namespace (default by default).
set -uo pipefail
NAMESPACE="${NAMESPACE:-default}"
kubectl -n "$NAMESPACE" delete deploy/ai-lab svc/ai-lab sa/ai-lab --ignore-not-found
ACCOUNT=$(aws sts get-caller-identity --query Account --output text 2>/dev/null) || { echo "AWS CLI not logged in: skipped IAM cleanup"; exit 0; }
for p in wildcard admin; do
  ROLE="trurisk-lab-${p}-role"; ARN="arn:aws:iam::${ACCOUNT}:policy/trurisk-lab-${p}"
  aws iam detach-role-policy --role-name "$ROLE" --policy-arn "$ARN" 2>/dev/null
  aws iam delete-role --role-name "$ROLE" 2>/dev/null && echo "deleted role $ROLE"
  aws iam delete-policy --policy-arn "$ARN" 2>/dev/null && echo "deleted policy trurisk-lab-${p}"
done
echo "cleanup done (the cluster's OIDC provider is left in place)"
