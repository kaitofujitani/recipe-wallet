# 食材（データベース設計書 3.2）
class CreateIngredients < ActiveRecord::Migration[8.1]
  def change
    create_table :ingredients do |t|
      # 持ち主。ユーザーを消したら、その人の食材も消す（ON DELETE CASCADE）
      # user_id だけの索引は作らない（下の (user_id, name) の索引を、外部キーの索引として使える）
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, limit: 50, null: false
      # DECIMAL(10,2): 全体で10桁、そのうち小数が2桁（例: 0.5個、12.5g）
      t.decimal :purchase_quantity, precision: 10, scale: 2, null: false
      t.string :unit, limit: 10, null: false
      t.integer :purchase_price, null: false

      t.timestamps

      # 同じユーザーが同じ名前の食材を2つ登録できない
      t.index [ :user_id, :name ], unique: true
      # アプリの入力チェックをすり抜けても、おかしな値が入らないようにする
      t.check_constraint "purchase_quantity > 0", name: "ingredients_purchase_quantity_positive"
      t.check_constraint "purchase_price >= 0", name: "ingredients_purchase_price_non_negative"
    end
  end
end
