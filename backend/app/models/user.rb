# ユーザー（データベース設計書 3.1）
class User < ApplicationRecord
  # 5回続けてログインに失敗したら、15分ロックする（API 設計書 2.4）
  MAX_FAILED_LOGINS = 5
  LOCK_DURATION = 15.minutes

  # 入力のチェックは下で自分で書く（has_secure_password の標準のチェックは文言が英語のため）
  has_secure_password validations: false
  has_many :sessions, dependent: :destroy
  # ユーザーを消したときは、データベースの ON DELETE CASCADE で食材も消える
  has_many :ingredients
  has_many :recipes
  has_many :cooking_logs
  has_many :purchases

  # 前後の空白を取り、小文字にそろえる（Taro と taro を同じユーザー名として扱う）
  normalizes :username, with: ->(username) { username.strip.downcase }

  validates :username, presence: { message: "ユーザー名を入力してください" }
  validates :username,
            format: { with: /\A[a-z0-9_]{3,30}\z/, message: "ユーザー名は英数字と _ で3〜30文字にしてください" },
            allow_blank: true
  validate :password_must_be_valid, if: -> { new_record? || password_digest_changed? }

  def locked?
    locked_until.present? && locked_until.future?
  end

  # ログインに失敗した回数を数え、5回目でロックする
  def record_failed_login!
    with_lock do
      count = failed_login_count + 1
      if count >= MAX_FAILED_LOGINS
        update!(failed_login_count: 0, locked_until: LOCK_DURATION.from_now)
      else
        update!(failed_login_count: count)
      end
    end
  end

  def reset_failed_logins!
    update!(failed_login_count: 0, locked_until: nil) if failed_login_count.positive? || locked_until
  end

  private
    # BCrypt は 72 バイトまでしか使わないので、上限を決める（API 設計書 2.2）
    def password_must_be_valid
      if password.blank?
        errors.add(:password, "パスワードを入力してください")
      elsif !password.length.between?(8, 72) || password.bytesize > 72
        errors.add(:password, "パスワードは8〜72文字で入力してください")
      end
    end
end
