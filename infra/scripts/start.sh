#!/bin/bash
# 見せるときに、RDS と EC2 を起動して画面を開けるようにする（インフラ構成書 3.2）。10〜15分ほどかかる。
# 見せ終わったら scripts/stop.sh で止める（止め忘れても、毎晩 2時に止まる）
#
# 使い方: bash infra/scripts/start.sh
set -euo pipefail

INFRA_DIR=$(cd "$(dirname "$0")/.." && pwd)
REGION=ap-southeast-2
output() { terraform -chdir="$INFRA_DIR" output -raw "$1"; }

INSTANCE_ID=$(output ec2_instance_id)
DB_ID=$(output rds_identifier)
DISTRIBUTION_ID=$(output cloudfront_distribution_id)
URL=$(output url)

# RDS を消しているあいだは、先に戻す（インフラ構成書 6.1）。データがないとアプリが動かないため
if [ -z "$DB_ID" ]; then
  echo "RDS を消しているので起動できない。インフラ構成書 6.1 の手順で RDS を戻してから、もう一度実行する" >&2
  exit 1
fi

# 1. RDS を起動し、使えるようになるまで待つ（アプリが起動するときにテーブルを用意するため、先に起動する）
status=$(aws rds describe-db-instances --region "$REGION" --db-instance-identifier "$DB_ID" --query 'DBInstances[0].DBInstanceStatus' --output text)
if [ "$status" = "stopped" ]; then
  echo "RDS を起動する"
  aws rds start-db-instance --region "$REGION" --db-instance-identifier "$DB_ID" >/dev/null
fi
echo "RDS が使えるようになるのを待つ（数分かかる）"
aws rds wait db-instance-available --region "$REGION" --db-instance-identifier "$DB_ID"

# 2. EC2 を起動する。起動すると、ECR から最新のイメージを取ってアプリを動かす
echo "EC2 を起動する"
aws ec2 start-instances --region "$REGION" --instance-ids "$INSTANCE_ID" >/dev/null
aws ec2 wait instance-running --region "$REGION" --instance-ids "$INSTANCE_ID"
EC2_DNS=$(aws ec2 describe-instances --region "$REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].PublicDnsName' --output text)

# 3. CloudFront の送り先を、EC2 の新しいアドレスにする。秘密のヘッダーも一緒に入れる（4.1・4.3）。
#    秘密の値は画面に出さず、このスクリプトの中だけで使う
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
aws cloudfront get-distribution-config --id "$DISTRIBUTION_ID" > "$WORK/current.json"
ETAG=$(jq -r '.ETag' "$WORK/current.json")
SECRET=$(aws ssm get-parameter --region "$REGION" --name /recipe-wallet/origin-verify-secret --with-decryption --query Parameter.Value --output text)
CURRENT_DNS=$(jq -r '.DistributionConfig.Origins.Items[0].DomainName' "$WORK/current.json")
CURRENT_SECRET=$(jq -r '.DistributionConfig.Origins.Items[0].CustomHeaders.Items[0].HeaderValue // ""' "$WORK/current.json")

if [ "$CURRENT_DNS" = "$EC2_DNS" ] && [ "$CURRENT_SECRET" = "$SECRET" ]; then
  echo "CloudFront の送り先は変わっていない"
else
  echo "CloudFront の送り先を入れ直す（反映に数分かかる）"
  jq --arg dns "$EC2_DNS" --arg secret "$SECRET" '
    .DistributionConfig
    | .Origins.Items[0].DomainName = $dns
    | .Origins.Items[0].CustomHeaders = { Quantity: 1, Items: [ { HeaderName: "X-Origin-Verify", HeaderValue: $secret } ] }
  ' "$WORK/current.json" > "$WORK/new.json"
  aws cloudfront update-distribution --id "$DISTRIBUTION_ID" --if-match "$ETAG" --distribution-config "file://$WORK/new.json" >/dev/null
  aws cloudfront wait distribution-deployed --id "$DISTRIBUTION_ID"
fi

# 4. ヘルスチェックで、アプリが動いていることを確かめる（最大 5分待つ）。
#    /api/health は秘密のヘッダーがないと断られるので、CloudFront → EC2 → Rails の全部がつながっているかがわかる
echo "アプリが動くのを待つ"
for _ in $(seq 1 30); do
  if [ "$(curl -s -o /dev/null -w '%{http_code}' "$URL/api/health")" = "200" ]; then
    echo "動いている: $URL"
    exit 0
  fi
  sleep 10
done
echo "5分待っても動かなかった。ログを見る: aws logs tail /recipe-wallet/app --region $REGION --since 15m" >&2
exit 1
