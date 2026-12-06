module Api
  # 買い物の記録の一覧（A-20）・追加（A-21）・変更（A-22）・削除（A-23）
  # どの操作も、ログイン中のユーザーの買い物だけを扱う（API 設計書 6.3）
  class PurchasesController < ApplicationController
    include MonthParam

    ATTRIBUTES = %i[purchased_on store item_name amount memo cooking_log_id].freeze

    before_action :set_purchase, only: %i[update destroy]

    def index
      month = parse_month
      return render_invalid_month if month.nil?

      # 料理名を出すので、結びつく作った記録もまとめて読む（1件ごとに SQL を実行しない）
      @purchases = Current.user.purchases
                              .includes(:cooking_log)
                              .where(purchased_on: month.all_month)
                              .order(purchased_on: :desc, id: :desc)
    end

    def create
      @purchase = Current.user.purchases.build
      save_and_render(:created)
    end

    def update
      save_and_render(:ok)
    end

    def destroy
      @purchase.destroy!
      head :no_content
    end

    private
      # ほかのユーザーの買い物の ID なら見つからず、404 になる
      def set_purchase
        @purchase = Current.user.purchases.find(params[:id])
      end

      # PUT は全体を書き換えるので、送られてこなかった項目は空として扱う。
      # cookingLogId を送らなければ（null なら）、料理と関係のない買い物になる
      def purchase_attributes
        permitted = params.permit(*ATTRIBUTES)
        ATTRIBUTES.index_with { |attribute| permitted[attribute] }
      end

      def save_and_render(status)
        @purchase.assign_attributes(purchase_attributes)
        return render_validation_error(@purchase) unless @purchase.save

        render :show, status:
      end
  end
end
