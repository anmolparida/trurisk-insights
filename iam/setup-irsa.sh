#!/usr/bin/env bash
# Bind the ai-lab service account to an over-permissive IAM role (EKS IRSA), AWS CLI only.
# Use ONLY in a throwaway AWS account. Undo with ../cleanup.sh.
#   CLUSTER_NAME=my-eks POLICY=wildcard ./iam/setup-irsa.sh     (wildcard | admin)
set -euo pipefail
: "${CLUSTER_NAME:?export CLUSTER_NAME}"
POLICY="${POLICY:-wildcard}"
NAMESPACE="${NAMESPACE:-default}"
SA=ai-lab
DIR="$(cd "$(dirname "$0")" && pwd)"
NAME="trurisk-lab-${POLICY}"
ROLE="${NAME}-role"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
POLICY_ARN="arn:aws:iam::${ACCOUNT}:policy/${NAME}"

# 1. OIDC provider for the cluster (create if missing)
ISSUER=$(aws eks describe-cluster --name "$CLUSTER_NAME" --query cluster.identity.oidc.issuer --output text)
OIDC="${ISSUER#https://}"
PROVIDER_ARN="arn:aws:iam::${ACCOUNT}:oidc-provider/${OIDC}"
if ! aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$PROVIDER_ARN" >/dev/null 2>&1; then
  echo "Creating OIDC provider for $CLUSTER_NAME"
  aws iam create-open-id-connect-provider --url "$ISSUER" --client-id-list sts.amazonaws.com >/dev/null 2>&1 || {
    HOST="${OIDC%%/*}"
    TP=$(echo | openssl s_client -servername "$HOST" -showcerts -connect "$HOST:443" 2>/dev/null \
         | awk '/BEGIN CERT/{c++} c{print > "/tmp/oidc-cert-" c ".pem"} /END CERT/{}' ; \
         LAST=$(ls /tmp/oidc-cert-*.pem | sort -V | tail -1); \
         openssl x509 -in "$LAST" -fingerprint -sha1 -noout | cut -d= -f2 | tr -d : | tr 'A-F' 'a-f'; rm -f /tmp/oidc-cert-*.pem)
    aws iam create-open-id-connect-provider --url "$ISSUER" --client-id-list sts.amazonaws.com --thumbprint-list "$TP" >/dev/null
  }
fi

# 2. Policy
aws iam get-policy --policy-arn "$POLICY_ARN" >/dev/null 2>&1 || \
  aws iam create-policy --policy-name "$NAME" --policy-document "file://${DIR}/${POLICY}-policy.json" >/dev/null

# 3. Role trusted by this service account only
TRUST=$(cat <<JSON
{"Version":"2012-10-17","Statement":[{"Effect":"Allow",
 "Principal":{"Federated":"${PROVIDER_ARN}"},
 "Action":"sts:AssumeRoleWithWebIdentity",
 "Condition":{"StringEquals":{"${OIDC}:sub":"system:serviceaccount:${NAMESPACE}:${SA}","${OIDC}:aud":"sts.amazonaws.com"}}}]}
JSON
)
if aws iam get-role --role-name "$ROLE" >/dev/null 2>&1; then
  aws iam update-assume-role-policy --role-name "$ROLE" --policy-document "$TRUST"
else
  aws iam create-role --role-name "$ROLE" --assume-role-policy-document "$TRUST" \
    --tags Key=purpose,Value=trurisk-insights-lab >/dev/null
fi
aws iam attach-role-policy --role-name "$ROLE" --policy-arn "$POLICY_ARN"

# 4. Annotate the service account and restart so the pod gets the role
kubectl -n "$NAMESPACE" annotate sa "$SA" --overwrite "eks.amazonaws.com/role-arn=arn:aws:iam::${ACCOUNT}:role/${ROLE}"
kubectl -n "$NAMESPACE" rollout restart deploy/ai-lab
kubectl -n "$NAMESPACE" rollout status deploy/ai-lab --timeout=300s
echo "ai-lab ($NAMESPACE) now runs as role ${ROLE} with ${POLICY_ARN}"
