# アプリを動かすもの: ECR・EC2・IAM ロール・秘密の値の入れ物・ログ（インフラ構成書 5章・8章・9章）

# ---- ECR（アプリのイメージ） ----
resource "aws_ecr_repository" "app" {
  name                 = local.name
  image_tag_mutability = "MUTABLE" # EC2 は起動するたびに latest を取る（9.1）

  image_scanning_configuration {
    scan_on_push = true # push したイメージに、知られた脆弱性がないかを調べる
  }
}

# 最新の5つのイメージだけを残す（9.1）
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "keep last 5 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = { type = "expire" }
    }]
  })
}

# ---- 秘密の値の入れ物（8章） ----
# Terraform は入れ物だけを作る。本当の値は scripts/put-secrets.sh が入れ、Terraform は値の変更を気にしない。
# こうすると、秘密の値が Terraform の state に入らない
resource "aws_ssm_parameter" "secret" {
  for_each = toset(["db-username", "db-password", "secret-key-base", "origin-verify-secret"])

  name  = "/${local.name}/${each.key}"
  type  = "SecureString"
  value = "set-by-put-secrets-sh"

  lifecycle {
    ignore_changes = [value]
  }
}

# ---- ログ（9.2） ----
resource "aws_cloudwatch_log_group" "app" {
  name              = "/${local.name}/app"
  retention_in_days = 7
}

# ---- EC2 の IAM ロール（必要な権限だけ。5章） ----
resource "aws_iam_role" "ec2" {
  name = "${local.name}-ec2"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# SSM のセッションマネージャーで操作できるようにする（SSH のポートは開けない）
resource "aws_iam_role_policy_attachment" "ec2_ssm" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "ec2_app" {
  name = "app"
  role = aws_iam_role.ec2.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EcrLogin"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*" # この操作は、対象を絞れない
      },
      {
        Sid      = "EcrPull"
        Effect   = "Allow"
        Action   = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:BatchCheckLayerAvailability"]
        Resource = aws_ecr_repository.app.arn
      },
      {
        # /recipe-wallet/db-admin-password も含む。scripts/create-db-user.sh が EC2 の中で読む。
        # コンテナからは EC2 の権限を使えない（hop limit 1）ので、アプリは読めない
        Sid      = "ReadAppSecrets"
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:GetParameters"]
        Resource = "arn:aws:ssm:${local.region}:${local.account_id}:parameter/${local.name}/*"
      },
      {
        Sid      = "WriteAppLogs"
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.app.arn}:*"
      },
    ]
  })
}

resource "aws_iam_instance_profile" "ec2" {
  name = "${local.name}-ec2"
  role = aws_iam_role.ec2.name
}

# ---- EC2 ----
# Amazon Linux 2023 の Arm 向けの最新の AMI
data "aws_ssm_parameter" "al2023_arm64" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_instance" "app" {
  ami                    = data.aws_ssm_parameter.al2023_arm64.value
  instance_type          = "t4g.micro"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.ec2.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2.name

  # 古い方式（IMDSv1）を狙った攻撃を防ぐ。コンテナからは使わないので、届く範囲（hop）は 1
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8 # AMI と同じ、いちばん小さい大きさ
    encrypted   = true
  }

  # 最初に起動したときに一度だけ動く。Docker・スワップ・アプリを動かす仕組み（systemd）を用意する
  user_data = templatefile("${path.module}/templates/user-data.sh.tftpl", {
    region     = local.region
    registry   = split("/", aws_ecr_repository.app.repository_url)[0]
    image      = "${aws_ecr_repository.app.repository_url}:latest"
    db_host    = try(aws_db_instance.main[0].address, "") # RDS を消しているあいだは空（EC2 には反映しない）
    db_name    = "recipewallet"
    log_group  = aws_cloudwatch_log_group.app.name
    param_path = "/${local.name}"
  })

  tags = { Name = local.name }

  lifecycle {
    # 新しい AMI が出るたびに EC2 を作り直さない。
    # user_data は最初に起動したときに一度だけ動くので、あとから変わっても今の EC2 には効かない。
    # RDS を消す・戻すとき（6.1）に、EC2 の設定が書き換わらないようにする
    ignore_changes = [ami, user_data]
  }
}
