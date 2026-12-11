#!/bin/bash
# 見せ終わったら EC2 と RDS を止める（インフラ構成書 3.1）。止めている間は、保存の料金だけになる
#
# 使い方: bash infra/scripts/stop.sh
set -euo pipefail

INFRA_DIR=$(cd "$(dirname "$0")/.." && pwd)
REGION=ap-southeast-2
output() { terraform -chdir="$INFRA_DIR" output -raw "$1"; }

INSTANCE_ID=$(output ec2_instance_id)
DB_ID=$(output rds_identifier)

echo "EC2 を止める"
aws ec2 stop-instances --region "$REGION" --instance-ids "$INSTANCE_ID" >/dev/null

if [ -z "$DB_ID" ]; then
  echo "RDS は消してあるので、止めるものはない"
else
  status=$(aws rds describe-db-instances --region "$REGION" --db-instance-identifier "$DB_ID" --query 'DBInstances[0].DBInstanceStatus' --output text)
  if [ "$status" = "available" ]; then
    echo "RDS を止める"
    aws rds stop-db-instance --region "$REGION" --db-instance-identifier "$DB_ID" >/dev/null
  else
    echo "RDS は止められる状態ではない（今: $status）"
  fi
fi

aws ec2 wait instance-stopped --region "$REGION" --instance-ids "$INSTANCE_ID"
echo "止めた（RDS が止まり切るまで、あと数分かかる）"
