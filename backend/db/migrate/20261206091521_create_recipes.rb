# レシピ（データベース設計書 3.3）
class CreateRecipes < ActiveRecord::Migration[8.1]
  def change
    create_table :recipes do |t|
      # user_id だけの索引は作らない（下の (user_id, name) の索引を、外部キーの索引として使える）
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, limit: 100, null: false
      # ENUM ではなく文字列と CHECK 制約にする（値を足すときにテーブルの定義を変えずに済む）
      t.string :category, limit: 20, null: false
      # SMALLINT（1〜99 なので小さい整数で足りる）
      t.integer :servings, limit: 2, null: false
      t.text :instructions

      t.timestamps

      # 一覧と料理名の検索で使う（データベース設計書 6章）
      t.index [ :user_id, :name ]
      t.check_constraint "category IN ('dish', 'sweets', 'other')", name: "recipes_category_valid"
      t.check_constraint "servings BETWEEN 1 AND 99", name: "recipes_servings_range"
    end
  end
end
