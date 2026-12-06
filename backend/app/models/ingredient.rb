# 食材（データベース設計書 3.2）
class Ingredient < ApplicationRecord
  belongs_to :user
  has_many :recipe_ingredients
  # この食材を材料に使っているレシピ（食材を消せるかどうかの確認に使う）
  has_many :recipes, through: :recipe_ingredients

  # 前後の空白を取り除いてからチェックする（API 設計書 5章）
  normalizes :name, :unit, with: ->(value) { value.strip }

  validates :name,
            presence: { message: "食材の名前を入力してください" },
            length: { maximum: 50, message: "食材の名前は50文字以内で入力してください" }
  validates :unit,
            presence: { message: "単位を入力してください" },
            length: { maximum: 10, message: "単位は10文字以内で入力してください" }
  validates :purchase_quantity,
            presence: { message: "買った量を入力してください" },
            numericality: { greater_than: 0, less_than_or_equal_to: 99_999_999.99,
                            message: "買った量は0より大きく、99,999,999.99以下の数にしてください",
                            allow_blank: true }
  validates :purchase_price,
            presence: { message: "値段を入力してください" },
            numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 9_999_999,
                            message: "値段は0〜9,999,999円の整数にしてください",
                            allow_blank: true }
  validates :purchase_quantity, decimal_places: { maximum: 2, message: "買った量は小数2桁までにしてください" }

  # 1単位あたりの値段（例: 卵 10個 250円 → 25）。表示用なので小数2桁で四捨五入する（API 設計書 4.2）
  def unit_price
    (purchase_price / purchase_quantity).round(2)
  end
end
