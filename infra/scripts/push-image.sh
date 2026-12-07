#!/bin/bash
# アプリのイメージを Arm 向けに作り、ECR に置く（インフラ構成書 9.1）。Docker Desktop を起動しておく。
# 次に EC2 を起動したとき（scripts/start.sh）に、このイメージで動く
#
# 使い方（リポジトリのルートで）: bash infra/scripts/push-image.sh
set -euo pipefail

INFRA_DIR=$(cd "$(dirname "$0")/.." && pwd)
REPO_ROOT=$(cd "$INFRA_DIR/.." && pwd)
REGION=ap-southeast-2
REPOSITORY_URL=$(terraform -chdir="$INFRA_DIR" output -raw ecr_repository_url)
REGISTRY=${REPOSITORY_URL%%/*}

aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"
docker build --platform linux/arm64 -t "$REPOSITORY_URL:latest" "$REPO_ROOT"
docker push "$REPOSITORY_URL:latest"
