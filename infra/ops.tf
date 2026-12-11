# 運用: 毎晩止める・料金の見張り（インフラ構成書 3.1・9.2）

# ---- 毎晩 2時（日本時間）に EC2 と RDS を止める ----
resource "aws_iam_role" "scheduler" {
  name = "${local.name}-scheduler"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "scheduler.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = { StringEquals = { "aws:SourceAccount" = local.account_id } }
    }]
  })
}

resource "aws_iam_role_policy" "scheduler" {
  name = "stop-app"
  role = aws_iam_role.scheduler.id
  policy = jsonencode({
    Version = "2012-10-17"
    # RDS を消しているあいだは、RDS を止める権限を外す
    Statement = concat(
      [{
        Effect   = "Allow"
        Action   = "ec2:StopInstances"
        Resource = aws_instance.app.arn
      }],
      [for db in aws_db_instance.main : {
        Effect   = "Allow"
        Action   = "rds:StopDBInstance"
        Resource = db.arn
      }],
    )
  })
}

resource "aws_scheduler_schedule" "stop_ec2" {
  name                         = "${local.name}-stop-ec2"
  schedule_expression          = "cron(0 2 * * ? *)"
  schedule_expression_timezone = "Asia/Tokyo"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:ec2:stopInstances"
    role_arn = aws_iam_role.scheduler.arn
    input    = jsonencode({ InstanceIds = [aws_instance.app.id] })

    # すでに止まっていれば失敗するが、やり直す必要はない
    retry_policy {
      maximum_retry_attempts = 0
    }
  }
}

resource "aws_scheduler_schedule" "stop_rds" {
  count = var.db_enabled ? 1 : 0

  name                         = "${local.name}-stop-rds"
  schedule_expression          = "cron(0 2 * * ? *)"
  schedule_expression_timezone = "Asia/Tokyo"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:rds:stopDBInstance"
    role_arn = aws_iam_role.scheduler.arn
    input    = jsonencode({ DbInstanceIdentifier = aws_db_instance.main[0].identifier })

    retry_policy {
      maximum_retry_attempts = 0
    }
  }
}

# ---- 料金の見張り ----
# クレジットを差し引く前の金額で見張る（クレジットがなくなったあとにかかる額がわかるように）
resource "aws_budgets_budget" "monthly" {
  name         = "${local.name}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_types {
    include_credit = false
  }

  # 予算の半分（約 1,500円）を超えたとき
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }

  # 予算（約 3,000円）を超えたとき
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }

  # 月末までに予算を超えそうなとき
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_email]
  }
}

# count を付ける前に作った仕組みを、作り直さずに stop_rds[0] として扱う
moved {
  from = aws_scheduler_schedule.stop_rds
  to   = aws_scheduler_schedule.stop_rds[0]
}
