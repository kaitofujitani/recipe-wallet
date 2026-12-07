# GitHub Actions がイメージを ECR に push するための権限（インフラ構成書 9.1）
# AWS のアクセスキーを GitHub に置かず、OIDC で、そのたびに一時的な権限を受け取る

variable "github_repository" {
  description = "イメージを push してよい GitHub のリポジトリ（owner/name）"
  type        = string
  default     = "kaitofujitani/recipe-wallet"
}

# GitHub Actions が発行する「どのリポジトリのどのブランチから来たか」の証明を、AWS が信じられるようにする
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

resource "aws_iam_role" "github_deploy" {
  name = "${local.name}-github-deploy"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          # このリポジトリの main ブランチからだけ。ほかのブランチ・PR・ほかのリポジトリからは使えない
          "token.actions.githubusercontent.com:sub" = "repo:${var.github_repository}:ref:refs/heads/main"
        }
      }
    }]
  })
}

# このアプリの ECR に push することだけ
resource "aws_iam_role_policy" "github_deploy" {
  name = "push-image"
  role = aws_iam_role.github_deploy.id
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
        Sid    = "EcrPush"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
        ]
        Resource = aws_ecr_repository.app.arn
      },
    ]
  })
}

output "github_deploy_role_arn" {
  description = "GitHub Actions が使うロール。リポジトリの変数 AWS_DEPLOY_ROLE_ARN に入れる"
  value       = aws_iam_role.github_deploy.arn
}
