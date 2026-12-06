# 買い物の記録（データベース設計書 3.6）
class Purchase < ApplicationRecord
  belongs_to :user
  # 料理と関係のない買い物では空
  belongs_to :cooking_log, optional: true

  # 前後の空白を取り除いてからチェックする（API 設計書 5章）
  normalizes :item_name, with: ->(value) { value.to_s.strip }
  normalizes :store, :memo, with: ->(value) { value.to_s.strip.presence }

  validates :purchased_on, past_date: { label: "買った日" }
  validates :item_name,
            presence: { message: "品名を入力してください" },
            length: { maximum: 100, message: "品名は100文字以内で入力してください" }
  validates :store, length: { maximum: 50, message: "お店は50文字以内で入力してください" }
  validates :amount,
            presence: { message: "金額を入力してください" },
            numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 9_999_999,
                            message: "金額は0〜9,999,999円の整数にしてください",
                            allow_blank: true }
  validates :memo, length: { maximum: 10_000, message: "メモは10,000文字以内で入力してください" }
  # 結びつける作った記録は、あって、この買い物の持ち主のものだけ（データベース設計書 5章）
  validate :cooking_log_must_be_owned

  # 結びつく作った記録の料理名（料理と関係のない買い物なら nil）
  def recipe_name
    cooking_log&.recipe_name
  end

  private
    # cooking_log_id が空なら、料理と関係のない買い物。
    # ない ID（cooking_log が nil になる）や、ほかのユーザーの記録の ID なら、エラーにする（API 設計書 4.5: A-21）
    # 「abc」のような数でない値は nil にされてしまうので、送られてきたままの値で空かどうかを見る
    def cooking_log_must_be_owned
      return if read_attribute_before_type_cast(:cooking_log_id).blank?
      return if cooking_log.present? && cooking_log.user_id == user_id

      errors.add(:cooking_log_id, "作った記録が見つかりません")
    end
end
