module Api
  # レシピの一覧と検索（A-09）・詳細（A-10）・登録（A-11）・変更（A-12）・削除（A-13）
  # どの操作も、ログイン中のユーザーのレシピだけを扱う（API 設計書 6.3）
  class RecipesController < ApplicationController
    before_action :set_recipe, only: %i[show update destroy]

    def index
      recipes = recipes_with_ingredients.order(:name)

      category = params[:category].presence
      if category
        return render_invalid_category unless category.is_a?(String) && Recipe.categories.key?(category)

        recipes = recipes.where(category:)
      end

      keyword = params[:q].to_s.strip
      recipes = recipes.search(keyword) if keyword.present?

      @recipes = recipes
    end

    def show
    end

    def create
      @recipe = Current.user.recipes.build
      save_and_render(:created)
    end

    def update
      save_and_render(:ok)
    end

    def destroy
      @recipe.destroy!
      head :no_content
    end

    private
      # 費用の計算で材料と食材を使うので、まとめて読んでおく（1件ごとに SQL が走らないように）
      def recipes_with_ingredients
        Current.user.recipes.includes(recipe_ingredients: :ingredient)
      end

      # ほかのユーザーのレシピの ID なら見つからず、404 になる
      def set_recipe
        @recipe = recipes_with_ingredients.find(params[:id])
      end

      def recipe_params
        params.permit(:name, :category, :servings, :instructions, ingredients: %i[ingredient_id quantity])
      end

      # PUT は全体を書き換えるので、送られてこなかった項目は空として扱う（入力のチェックで 400 になる）
      def recipe_attributes
        %i[name category servings instructions].index_with { |attribute| recipe_params[attribute] }
      end

      # 材料の食材は、ログイン中のユーザーの食材から探す。見つからなければ nil にして、モデルのチェックで 400 にする
      def ingredient_rows
        rows = recipe_params[:ingredients] || []
        owned = Current.user.ingredients.where(id: rows.pluck(:ingredient_id)).index_by(&:id)
        rows.map { |row| { ingredient: owned[row[:ingredient_id].to_i], quantity: row[:quantity] } }
      end

      def save_and_render(status)
        @recipe.assign_attributes(recipe_attributes)
        @recipe.replace_ingredients(ingredient_rows)
        return render_validation_error(@recipe) unless @recipe.save

        # 保存した材料と食材を読み直してから返す
        @recipe = recipes_with_ingredients.find(@recipe.id)
        render :show, status:
      end

      def render_invalid_category
        render_error(:bad_request, "VALIDATION_ERROR", "入力に誤りがあります",
                     field_errors: [ { field: "category", message: "カテゴリを選んでください" } ])
      end
  end
end
