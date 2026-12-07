#!/bin/bash
# Parameter Store に秘密の値を入れる（インフラ構成書 8章）。terraform apply のあとに一度だけ実行する。
# まだ入っていない（Terraform が入れた仮の値のままの）ものだけを作る。入っているものは変えない。
# 値は画面に出さない。Git にも Terraform の state にも入らない
#
# 使い方: bash infra/scripts/put-secrets.sh
set -euo pipefail

REGION=ap-southeast-2
PREFIX=/recipe-wallet
PLACEHOLDER=set-by-put-secrets-sh

current() {
  aws ssm get-parameter --region "$REGION" --name "$PREFIX/$1" --with-decryption --query Parameter.Value --output text
}

put() {
  local name=$1 value=$2
  if [ "$(current "$name")" != "$PLACEHOLDER" ]; then
    echo "$name: もう入っているので変えない"
    return
  fi
  aws ssm put-parameter --region "$REGION" --name "$PREFIX/$name" --type SecureString --overwrite --value "$value" >/dev/null
  echo "$name: 入れた"
}

# アプリが RDS につなぐユーザー（管理者ではない。scripts/create-db-user.sh で作る）
put db-username recipewallet_app
put db-password "$(openssl rand -hex 24)"
# Rails が Cookie の署名に使う
put secret-key-base "$(openssl rand -hex 64)"
# CloudFront が EC2 に送るときに付ける秘密のヘッダーの値
put origin-verify-secret "$(openssl rand -hex 32)"
