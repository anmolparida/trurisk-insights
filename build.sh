#!/usr/bin/env bash
# Build and push the lab image to a registry your cluster can pull from.
#   IMAGE=123456789012.dkr.ecr.us-east-1.amazonaws.com/trurisk-lab:1 ./build.sh
# Builds linux/amd64 by default (most EKS nodes); set PLATFORM=linux/arm64 for Graviton.
set -euo pipefail
: "${IMAGE:?export IMAGE=<registry>/<repo>:<tag>}"
PLATFORM="${PLATFORM:-linux/amd64}"
cd "$(dirname "$0")"

if [[ $IMAGE == *.dkr.ecr.*.amazonaws.com/* ]]; then
  REG="${IMAGE%%/*}"; REGION=$(echo "$REG" | cut -d. -f4); REPO="${IMAGE#*/}"; REPO="${REPO%%:*}"
  aws ecr describe-repositories --repository-names "$REPO" --region "$REGION" >/dev/null 2>&1 || \
    aws ecr create-repository --repository-name "$REPO" --region "$REGION" >/dev/null
  aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REG"
fi

docker buildx build --platform "$PLATFORM" -t "$IMAGE" --push "$@" .
echo "pushed $IMAGE"
