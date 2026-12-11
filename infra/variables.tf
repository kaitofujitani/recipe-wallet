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

# ---- RDS を消す・戻す（インフラ構成書 6.1）----
# しばらく見せないときは、最後のスナップショットを残して RDS を消し、ストレージの料金（月 約410円）をなくす

variable "db_enabled" {
  description = "RDS を作るかどうか。false にすると、最後のスナップショット（recipe-wallet-final）を残して RDS を消す"
  type        = bool
  default     = true
}

variable "db_deletion_protection" {
  description = "RDS の削除の保護。消す前に、RDS を起動した状態で false にして一度 apply する（止まっている RDS は設定を変えられない）"
  type        = bool
  default     = true
}

variable "db_restore_snapshot" {
  description = "RDS を戻すときに使うスナップショットの名前（例: recipe-wallet-final）。null なら空の RDS を作る"
  type        = string
  default     = null
}
