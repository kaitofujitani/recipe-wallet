#!/bin/bash
# RDS に、アプリがつなぐユーザー（管理者ではない）を作る（インフラ構成書 6章）。最初に一度だけ実行する。
# put-secrets.sh で値を入れ、RDS と EC2 が動いている状態で使う。
#
# EC2 の中で動かす（SSM の Run Command）。管理者のパスワードは EC2 が Parameter Store から読むので、
# このパソコンや、Run Command の履歴には出てこない
#
# 使い方: bash infra/scripts/create-db-user.sh
set -euo pipefail

INFRA_DIR=$(cd "$(dirname "$0")/.." && pwd)
REGION=ap-southeast-2
output() { terraform -chdir="$INFRA_DIR" output -raw "$1"; }

INSTANCE_ID=$(output ec2_instance_id)
DB_HOST=$(output rds_address)

# EC2 の中で動かすコマンド。秘密の値は EC2 の中で読み、引数には入れない
read -r -d '' REMOTE <<EOF || true
set -euo pipefail
param() { aws ssm get-parameter --region $REGION --name "/recipe-wallet/\$1" --with-decryption --query Parameter.Value --output text; }
APP_USER=\$(param db-username)
APP_PASSWORD=\$(param db-password)
export MYSQL_PWD=\$(param db-admin-password)
# マイグレーションでテーブルを作り変えるので、recipewallet のデータベースの中だけ、テーブルの作成・変更もできるようにする
docker run --rm -i -e MYSQL_PWD mysql:8.4 mysql -h $DB_HOST -u admin <<SQL
CREATE USER IF NOT EXISTS '\$APP_USER'@'%' IDENTIFIED BY '\$APP_PASSWORD';
ALTER USER '\$APP_USER'@'%' IDENTIFIED BY '\$APP_PASSWORD';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, DROP, INDEX, REFERENCES ON recipewallet.* TO '\$APP_USER'@'%';
SQL
echo "アプリ用のユーザー \$APP_USER を作った"
EOF

COMMAND_ID=$(aws ssm send-command --region "$REGION" --instance-ids "$INSTANCE_ID" \
  --document-name AWS-RunShellScript \
  --parameters "$(jq -n --arg c "$REMOTE" '{commands: [$c]}')" \
  --query Command.CommandId --output text)

echo "EC2 で実行している（1〜2分かかる）"
aws ssm wait command-executed --region "$REGION" --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID" || true
aws ssm get-command-invocation --region "$REGION" --command-id "$COMMAND_ID" --instance-id "$INSTANCE_ID" \
  --query '[Status, StandardOutputContent, StandardErrorContent]' --output text
