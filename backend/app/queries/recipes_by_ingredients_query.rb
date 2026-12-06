# 家にある食材から作れるレシピを探す（データベース設計書 4.5・API 設計書 4.3: A-14）
#
# 1. SQL で、レシピごとに「足りない材料の数」を数え、少ない順・料理名の順に並べた ID を取り出す
#    （選んだ食材を1つも使わないレシピは HAVING で外す）
# 2. その ID のレシピを、材料と食材ごとまとめて読み、費用と足りない材料の名前を出す（N+1 にしない）
class RecipesByIngredientsQuery
  # 1件分の結果。missing_ingredients は、レシピの材料の並び順の Ingredient
  Result = Data.define(:recipe, :total_ingredients, :missing_ingredients) do
    def missing_count = missing_ingredients.size
  end

  def initialize(user:, ingredient_ids:)
    @user = user
    @ingredient_ids = ingredient_ids
  end

  def call
    ids = matched_recipe_ids
    recipes = @user.recipes.includes(recipe_ingredients: :ingredient).where(id: ids).index_by(&:id)

    ids.map do |id|
      recipe = recipes[id]
      missing = recipe.recipe_ingredients.reject { |row| row.ingredient_id.in?(@ingredient_ids) }.map(&:ingredient)
      Result.new(recipe:, total_ingredients: recipe.recipe_ingredients.size, missing_ingredients: missing)
    end
  end

  private
    # 次のような SQL になる（? には選んだ食材の ID が入る）
    #   SELECT recipes.id FROM recipes
    #   INNER JOIN recipe_ingredients ON recipe_ingredients.recipe_id = recipes.id
    #   WHERE recipes.user_id = ?
    #   GROUP BY recipes.id
    #   HAVING SUM(CASE WHEN recipe_ingredients.ingredient_id IN (?) THEN 1 ELSE 0 END) > 0
    #   ORDER BY COUNT(*) - SUM(CASE WHEN ... THEN 1 ELSE 0 END), recipes.name
    def matched_recipe_ids
      have = ActiveRecord::Base.sanitize_sql_array(
        [ "SUM(CASE WHEN recipe_ingredients.ingredient_id IN (?) THEN 1 ELSE 0 END)", @ingredient_ids ]
      )
      @user.recipes
           .joins(:recipe_ingredients)
           .group("recipes.id")
           .having("#{have} > 0")
           .order(Arel.sql("COUNT(*) - #{have}"), :name)
           .pluck(:id)
    end
end
