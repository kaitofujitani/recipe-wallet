module Api
  # 作った記録の一覧（A-15）・詳細（A-16）・追加（A-17）・変更（A-18）・削除（A-19）
  # どの操作も、ログイン中のユーザーの記録だけを扱う（API 設計書 6.3）
  class CookingLogsController < ApplicationController
    MONTH_FORMAT = /\A(\d{4})-(0[1-9]|1[0-2])\z/

    before_action :set_cooking_log, only: %i[show update destroy]

    def index
      month = parse_month
      return render_invalid_month if month.nil?

      @cooking_logs = Current.user.cooking_logs
                                  .where(cooked_on: month.all_month)
                                  .with_purchased_total
                                  .order(cooked_on: :desc, id: :desc)
    end

    def show
    end

    # 作った記録と買ったものを、1つのトランザクションで保存する（save が1つのトランザクションの中で、両方を保存する）
    def create
      @cooking_log = Current.user.cooking_logs.build(cooked_on: cooking_log_params[:cooked_on], note: cooking_log_params[:note])
      @cooking_log.copy_from_recipe(find_recipe)
      @cooking_log.add_purchases(purchase_rows)
      return render_validation_error(@cooking_log) unless @cooking_log.save

      @cooking_log = cooking_logs_with_purchases.find(@cooking_log.id)
      render :show, status: :created
    end

    # 変えられるのは、作った日と感想だけ。レシピと費用は、記録したときの値を残す（API 設計書 4.4: A-18）
    def update
      @cooking_log.assign_attributes(cooked_on: cooking_log_params[:cooked_on], note: cooking_log_params[:note])
      return render_validation_error(@cooking_log) unless @cooking_log.save

      render :show
    end

    def destroy
      @cooking_log.destroy!
      head :no_content
    end

    private
      def cooking_logs_with_purchases
        Current.user.cooking_logs.includes(:purchases)
      end

      # ほかのユーザーの記録の ID なら見つからず、404 になる
      def set_cooking_log
        @cooking_log = cooking_logs_with_purchases.find(params[:id])
      end

      # permit に書いた形（文字や数）だけを受け取る。配列やオブジェクトが送られてきても無視する
      def cooking_log_params
        params.permit(:recipe_id, :cooked_on, :note, purchases: %i[item_name store amount memo])
      end

      # レシピは、ログイン中のユーザーのものから探す。見つからなければ nil にして、モデルのチェックで 400 にする。
      # 費用を計算するので、材料と食材もまとめて読む
      def find_recipe
        Current.user.recipes.includes(recipe_ingredients: :ingredient).find_by(id: cooking_log_params[:recipe_id].to_s)
      end

      def purchase_rows
        (cooking_log_params[:purchases] || []).map { |row| row.to_h.symbolize_keys }
      end

      # month=2026-12 を、その月の1日にする。省いたら今月。形が違えば nil（400 にする）
      def parse_month
        return Date.current.beginning_of_month if params[:month].blank?

        match = params[:month].to_s.match(MONTH_FORMAT)
        match && Date.new(match[1].to_i, match[2].to_i, 1)
      end

      def render_invalid_month
        render_error(:bad_request, "VALIDATION_ERROR", "入力に誤りがあります",
                     field_errors: [ { field: "month", message: "月は 2026-12 のような形にしてください" } ])
      end
  end
end
