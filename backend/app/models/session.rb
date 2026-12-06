# ログインのセッション（データベース設計書 3.7）
# updated_at を「最後に使った日時」として使い、30日使わなければ期限切れにする（API 設計書 2.1）
class Session < ApplicationRecord
  TTL = 30.days

  belongs_to :user

  scope :expired, -> { where(updated_at: ...TTL.ago) }

  def expired?
    updated_at < TTL.ago
  end
end
