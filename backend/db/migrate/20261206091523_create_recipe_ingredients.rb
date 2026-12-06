# レシピの材料（データベース設計書 3.4）
class CreateRecipeIngredients < ActiveRecord::Migration[8.1]
  def change
    create_table :recipe_ingredients do |t|
      # レシピを消したら材料も消える
      # recipe_id だけの索引は作らない（下の (recipe_id, ingredient_id) の索引を使える）
      t.references :recipe, null: false, foreign_key: { on_delete: :cascade }, index: false
      # 使われている食材は消せない（RESTRICT）
      t.references :ingredient, null: false, foreign_key: { on_delete: :restrict }
      t.decimal :quantity, precision: 10, scale: 2, null: false
      t.integer :sort_order, null: false

      t.timestamps

      # 1つのレシピに同じ食材を2回入れない
      t.index [ :recipe_id, :ingredient_id ], unique: true
      t.check_constraint "quantity > 0", name: "recipe_ingredients_quantity_positive"
    end
  end
end
