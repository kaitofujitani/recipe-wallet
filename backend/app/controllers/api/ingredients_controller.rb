module Api
  # 食材の一覧（A-05）・登録（A-06）・変更（A-07）・削除（A-08）
  # どの操作も、ログイン中のユーザーの食材だけを扱う（API 設計書 6.3）
  class IngredientsController < ApplicationController
    ATTRIBUTES = %i[name purchase_quantity unit purchase_price].freeze

    before_action :set_ingredient, only: %i[update destroy]

    def index
      @ingredients = Current.user.ingredients.order(:name)
    end

    def create
      @ingredient = Current.user.ingredients.build(ingredient_attributes)
      save_and_render(:created)
    end

    def update
      @ingredient.assign_attributes(ingredient_attributes)
      save_and_render(:ok)
    end

    # レシピで使われている食材は消せない（API 設計書 4.2: A-08）
    def destroy
      return render_in_use if @ingredient.recipes.exists?

      @ingredient.destroy!
      head :no_content
    rescue ActiveRecord::InvalidForeignKey
      # 確かめたあと、消すまでの間にレシピで使われたとき（データベースの外部キーで止まる）
      render_in_use
    end

    private
      # ほかのユーザーの食材の ID なら見つからず、404 になる（ErrorResponses が RecordNotFound を 404 にする）
      def set_ingredient
        @ingredient = Current.user.ingredients.find(params[:id])
      end

      # PUT は全体を書き換えるので、送られてこなかった項目は空として扱う（入力のチェックで 400 になる）
      def ingredient_attributes
        permitted = params.permit(*ATTRIBUTES)
        ATTRIBUTES.index_with { |attribute| permitted[attribute] }
      end

      def save_and_render(status)
        return render_validation_error(@ingredient) if @ingredient.invalid?
        return render_name_taken if name_taken?

        @ingredient.save!
        render :show, status:
      rescue ActiveRecord::RecordNotUnique
        # ほぼ同時に同じ名前で登録されたとき（データベースの UNIQUE で止まる）
        render_name_taken
      end

      # 同じユーザーの、自分以外の食材に同じ名前があるか
      def name_taken?
        Current.user.ingredients.where(name: @ingredient.name).where.not(id: @ingredient.id).exists?
      end

      # 使っているレシピも返し、画面で一覧を出せるようにする
      def render_in_use
        recipes = @ingredient.recipes.order(:name).map { |recipe| { id: recipe.id, name: recipe.name } }
        render json: { code: "CONFLICT", message: "この食材はレシピで使われているため削除できません", recipes: },
               status: :conflict
      end

      def render_name_taken
        render_error(:conflict, "CONFLICT", "同じ名前の食材があります",
                     field_errors: [ { field: "name", message: "同じ名前の食材があります" } ])
      end
  end
end
