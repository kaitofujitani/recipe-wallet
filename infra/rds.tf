# RDS（MySQL 8.4。インフラ構成書 6章）

# 管理者のパスワード。ephemeral（その場かぎり）なので、Terraform の state に残らない。
# RDS と Parameter Store の両方に、同じ実行の中で write-only の項目として渡す（8章）
ephemeral "random_password" "db_admin" {
  length  = 32
  special = false
}

# 人（scripts/create-db-user.sh）が、アプリ用のユーザーを作るときだけ読む。
# Secrets Manager（1つ 月 約60円）ではなく、料金のかからない Parameter Store に置く
resource "aws_ssm_parameter" "db_admin_password" {
  name             = "/${local.name}/db-admin-password"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.db_admin.result
  value_wo_version = 1
}

resource "aws_db_subnet_group" "main" {
  name       = local.name
  subnet_ids = [for subnet in aws_subnet.private : subnet.id]
}

# 文字コード・照合順序・タイムゾーンを、ローカルの compose.yaml とそろえる（データベース設計書 1章）
resource "aws_db_parameter_group" "main" {
  name   = local.name
  family = "mysql8.4"

  parameter {
    name  = "character_set_server"
    value = "utf8mb4"
  }

  parameter {
    name  = "collation_server"
    value = "utf8mb4_ja_0900_as_cs"
  }

  parameter {
    name  = "time_zone"
    value = "UTC"
  }
}

resource "aws_db_instance" "main" {
  count = var.db_enabled ? 1 : 0

  identifier     = local.name
  engine         = "mysql"
  engine_version = "8.4"
  instance_class = "db.t4g.micro" # いちばん安い種類

  allocated_storage = 20 # MySQL で選べるいちばん小さい大きさ
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = "recipewallet"
  username = "admin"
  # 管理者のパスワード。write-only（_wo）の項目なので、Terraform の state には残らない。
  # 値を変えたいときは password_wo_version を 1 つ上げる
  password_wo         = ephemeral.random_password.db_admin.result
  password_wo_version = 1

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  parameter_group_name   = aws_db_parameter_group.main.name
  availability_zone      = "${local.region}a" # EC2 と同じ AZ
  multi_az               = false              # 予備を持たない（料金が倍になるため）
  publicly_accessible    = false              # EC2 からだけつなぐ

  # 自動バックアップを7日分残す（要件定義書 P-02）。毎晩 2時（日本時間）に止める前の 1時ごろに取る
  backup_retention_period = 7
  backup_window           = "16:00-16:30"         # UTC（日本時間 1:00〜1:30）
  maintenance_window      = "sun:16:40-sun:17:10" # UTC（日本時間 月曜 1:40〜2:10）
  copy_tags_to_snapshot   = true

  auto_minor_version_upgrade = true

  # 間違えて消さないようにする。消すときは、最後のスナップショットを残す（6.1）
  deletion_protection       = var.db_deletion_protection
  skip_final_snapshot       = false
  final_snapshot_identifier = "${local.name}-final"

  # 戻すときは、このスナップショットのデータから作る。同じ名前（identifier）で作るので、接続先のアドレスも前と同じになる
  snapshot_identifier = var.db_restore_snapshot

  lifecycle {
    # 戻したあとに db_restore_snapshot を null に戻しても、RDS を作り直さない
    ignore_changes = [snapshot_identifier]
  }
}

# count を付ける前に作った RDS を、作り直さずに main[0] として扱う
moved {
  from = aws_db_instance.main
  to   = aws_db_instance.main[0]
}
