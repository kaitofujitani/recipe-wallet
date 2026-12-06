# 買い物の記録（データベース設計書 3.6）
class CreatePurchases < ActiveRecord::Migration[8.1]
  def change
    create_table :purchases do |t|
      # user_id だけの索引は作らない（下の (user_id, purchased_on) の索引を、外部キーの索引として使える）
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      # どの作った記録のために買ったか。作った記録を消しても、お金を使ったことは変わらないので、買い物は残す（SET NULL）
      t.references :cooking_log, foreign_key: { on_delete: :nullify }
      t.date :purchased_on, null: false
      t.string :store, limit: 50
      t.string :item_name, limit: 100, null: false
      t.integer :amount, null: false
      t.text :memo

      t.timestamps

      # 買い物の記録の一覧と、月ごとの食費で使う（データベース設計書 6章）
      t.index [ :user_id, :purchased_on ]
      t.check_constraint "amount >= 0", name: "purchases_amount_not_negative"
    end
  end
end
