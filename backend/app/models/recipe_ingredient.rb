# レシピの材料（データベース設計書 3.4）。量の単位は、食材の単位と同じ
class RecipeIngredient < ApplicationRecord
  belongs_to :recipe
  belongs_to :ingredient

  validates :quantity,
            presence: { message: "使う量を入力してください" },
            numericality: { greater_than: 0, less_than_or_equal_to: 99_999_999.99,
                            message: "使う量は0より大きく、99,999,999.99以下の数にしてください",
                            allow_blank: true }
  validates :quantity, decimal_places: { maximum: 2, message: "使う量は小数2桁までにしてください" }

  # この材料の費用（四捨五入する前）。データベース設計書 4.2
  # 値段 ÷ 買った量 × 使う量 と同じだが、割り算を最後にして、割り切れないときの誤差を小さくする
  def exact_cost
    ingredient.purchase_price * quantity / ingredient.purchase_quantity
  end

  # 表示用の、材料ごとの費用（円）。合計にはこれを足さず、Recipe#total_cost を使う
  def cost
    exact_cost.round
  end
end
