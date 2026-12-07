module Api
  # 月ごとの食費（A-24）
  class ReportsController < ApplicationController
    include MonthParam

    DEFAULT_MONTHS = 6
    MAX_MONTHS = 24

    def monthly
      to = params[:to].blank? ? Date.current.beginning_of_month : month_from(params[:to])
      return render_range_error("to", "月は 2026-12 のような形にしてください") if to.nil?

      # from を省いたら、to までの6か月分
      from = params[:from].blank? ? to << (DEFAULT_MONTHS - 1) : month_from(params[:from])
      return render_range_error("from", "月は 2026-07 のような形にしてください") if from.nil?
      return render_range_error("to", "終わりの月は、始めの月と同じか後にしてください") if from > to
      # 一度に読む月の数に上限を決める（とても長い期間を指定されて、重くならないように）
      return render_range_error("from", "期間は#{MAX_MONTHS}か月以内にしてください") if month_count(from, to) > MAX_MONTHS

      @rows = MonthlyReportQuery.new(user: Current.user, from:, to:).call
    end

    private
      def month_count(from, to)
        (to.year * 12 + to.month) - (from.year * 12 + from.month) + 1
      end

      def render_range_error(field, message)
        render_error(:bad_request, "VALIDATION_ERROR", "入力に誤りがあります", field_errors: [ { field:, message: } ])
      end
  end
end
