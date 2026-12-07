# 人によって変わる値。terraform.tfvars に書く（Git には入れない。見本は terraform.tfvars.example）

variable "allowed_ips" {
  description = "CloudFront で開けてよいブラウザの IP（例: [\"203.0.113.10\"]）。空にすると誰でも開ける（提出するとき。インフラ構成書 7章）"
  type        = list(string)
}

variable "budget_email" {
  description = "料金が予算を超えそう・超えたときに知らせるメールアドレス（インフラ構成書 9.2）"
  type        = string
}

variable "budget_usd" {
  description = "月の予算（ドル）。約 3,000円"
  type        = number
  default     = 20
}
