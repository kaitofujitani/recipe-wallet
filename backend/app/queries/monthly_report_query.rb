# 月ごとの食費（データベース設計書 4.3・API 設計書 4.6: A-24）
#
# 食費は、買い物の記録だけを合計する。作った記録の費用（計算した費用）は足さない（要件定義書 4.1「食費の数え方」）。
# 内訳は「料理のための買い物（作った記録と結びつくもの）」と「それ以外」の2つ
class MonthlyReportQuery
  Row = Data.define(:month, :total, :for_cooking, :other)

  # from・to は、それぞれの月の1日
  def initialize(user:, from:, to:)
    @user = user
    @from = from
    @to = to
  end

  # from から to までの月を、古い順にすべて返す。買い物のない月も 0 にする（グラフの横軸が飛ばないように）
  def call
    totals = monthly_totals
    months.map do |month|
      key = month.strftime("%Y-%m")
      total, for_cooking, other = totals.fetch(key, [ 0, 0, 0 ])
      Row.new(month: key, total:, for_cooking:, other:)
    end
  end

  private
    def months
      (0..).lazy.map { |i| @from >> i }.take_while { |month| month <= @to }.to_a
    end

    # 次のような SQL になる（データベース設計書 4.3）
    #   SELECT DATE_FORMAT(purchased_on, '%Y-%m'),
    #          SUM(amount),
    #          SUM(CASE WHEN cooking_log_id IS NOT NULL THEN amount ELSE 0 END),
    #          SUM(CASE WHEN cooking_log_id IS NULL THEN amount ELSE 0 END)
    #   FROM purchases
    #   WHERE user_id = ? AND purchased_on BETWEEN ? AND ?
    #   GROUP BY DATE_FORMAT(purchased_on, '%Y-%m')
    # 結果は { "2026-12" => [1800, 800, 1000] } の形にする
    def monthly_totals
      month = Arel.sql("DATE_FORMAT(purchased_on, '%Y-%m')")
      @user.purchases
           .where(purchased_on: @from..@to.end_of_month)
           .group(month)
           .pluck(month,
                  Arel.sql("SUM(amount)"),
                  Arel.sql("SUM(CASE WHEN cooking_log_id IS NOT NULL THEN amount ELSE 0 END)"),
                  Arel.sql("SUM(CASE WHEN cooking_log_id IS NULL THEN amount ELSE 0 END)"))
           .to_h { |key, *sums| [ key, sums.map(&:to_i) ] }
    end
end
