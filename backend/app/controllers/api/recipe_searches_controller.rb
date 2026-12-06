module Api
  # 家にある食材から探す（A-14）
  class RecipeSearchesController < ApplicationController
    MAX_INGREDIENT_IDS = 500

    def index
      ingredient_ids = parse_ingredient_ids
      return render_invalid_ingredient_ids if ingredient_ids.nil?

      @results = RecipesByIngredientsQuery.new(user: Current.user, ingredient_ids:).call
    end

    private
      # ingredientIds=3,8,12 を [3, 8, 12] にする。空・数でないもの・多すぎるときは nil（400 にする）。
      # ほかのユーザーの食材の ID が混ざっても、自分のレシピの材料には出てこないので、結果は変わらない
      def parse_ingredient_ids
        raw = params[:ingredientIds]
        return nil unless raw.is_a?(String)

        values = raw.split(",").map(&:strip)
        return nil if values.empty? || values.size > MAX_INGREDIENT_IDS
        return nil unless values.all? { |value| value.match?(/\A[1-9]\d{0,18}\z/) }

        values.map(&:to_i).uniq
      end

      def render_invalid_ingredient_ids
        render_error(:bad_request, "VALIDATION_ERROR", "入力に誤りがあります",
                     field_errors: [ { field: "ingredientIds", message: "家にある食材を1つ以上選んでください" } ])
      end
  end
end
