# GitHub Actions がイメージを ECR に push するための権限（インフラ構成書 9.1）
# AWS のアクセスキーを GitHub に置かず、OIDC で、そのたびに一時的な権限を受け取る

# このリポジトリは GitHub の immutable subject を使うので、証明の sub に、名前だけでなく
# アカウントとリポジトリの番号も入る（repo:<owner>@<owner_id>/<repo>@<repo_id>:ref:...）。
# 名前を消して同じ名前で作り直されても、番号が違うので、なりすませない。
# 今の値は gh api repos/<owner>/<repo>/actions/oidc/customization/sub の sub_claim_prefix で確かめられる
variable "github_sub_prefix" {
  description = "イメージを push してよい GitHub のリポジトリの、OIDC の sub の先頭"
  type        = string
  default     = "repo:kaitofujitani@312973771/recipe-wallet@1484555570"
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
          "token.actions.githubusercontent.com:sub" = "${var.github_sub_prefix}:ref:refs/heads/main"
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
