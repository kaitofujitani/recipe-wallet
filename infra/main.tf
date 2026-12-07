# recipe-wallet の AWS の環境（インフラ構成書）
# 使い方: terraform -chdir=infra init → plan で中身を確かめてから apply
#
# state（いま AWS に何があるかの記録）は、このパソコンの infra/terraform.tfstate に置き、Git には入れない。
# 秘密の値は state にも入れない。Parameter Store の値は scripts/put-secrets.sh で入れ、
# CloudFront の秘密のヘッダーは scripts/start.sh が入れる（インフラ構成書 8章）

terraform {
  required_version = ">= 1.11" # write-only（_wo）の項目を使うため

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }
}

provider "aws" {
  # 所属する組織の決まりで東京が使えないため、シドニー（インフラ構成書 1章）
  region = "ap-southeast-2"

  # 作るものすべてに付ける。AWS の画面や請求で、このアプリのものを見分けられる
  default_tags {
    tags = {
      Project   = "recipe-wallet"
      ManagedBy = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  name       = "recipe-wallet"
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
}
