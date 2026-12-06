# 一覧の ?month=2026-12 を読む（API 設計書 4.4・4.5: A-15・A-20）。作った記録と買い物の記録で共通
module MonthParam
  extend ActiveSupport::Concern

  MONTH_FORMAT = /\A(\d{4})-(0[1-9]|1[0-2])\z/

  private
    # month=2026-12 を、その月の1日にする。省いたら今月（日本の時間）。形が違えば nil（400 にする）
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
