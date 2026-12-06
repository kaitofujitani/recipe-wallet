# 作った記録（データベース設計書 3.5）
class CreateCookingLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :cooking_logs do |t|
      # user_id だけの索引は作らない（下の (user_id, cooked_on) の索引を、外部キーの索引として使える）
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      # レシピを消しても記録は残す。レシピとの結びつきだけが外れる（SET NULL）
      t.references :recipe, foreign_key: { on_delete: :nullify }
      # 料理名と費用は、記録したときの値をコピーして持つ（あとでレシピや値段が変わっても、記録は変わらない）
      t.string :recipe_name, limit: 100, null: false
      t.date :cooked_on, null: false
      # レシピ全体の費用（円）。何人分かで割る前の額
      t.integer :cost, null: false
      t.text :note

      t.timestamps

      # 作った記録の一覧（日付順）で使う（データベース設計書 6章）
      t.index [ :user_id, :cooked_on ]
      t.check_constraint "cost >= 0", name: "cooking_logs_cost_not_negative"
    end
  end
end
