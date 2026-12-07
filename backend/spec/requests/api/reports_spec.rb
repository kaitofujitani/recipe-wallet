require "rails_helper"

RSpec.describe "月ごとの食費（A-24）", type: :request do
  let(:user) { create(:user) }

  # 「今日」を 2026年12月6日（日本の時間）に止める
  around { |example| travel_to(Time.zone.local(2026, 12, 6, 8, 0)) { example.run } }

  it "ログインしていなければ 401" do
    get "/api/reports/monthly", as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログインしているとき" do
    before { sign_in(user) }

    def rows = response.parsed_body

    it "作った記録のための買い物 800円 と、それ以外 1,000円 で、その月の食費は 1,800円（要件定義書 T-10）" do
      log = create(:cooking_log, user:, cost: 180, cooked_on: "2026-12-05")
      create(:purchase, user:, cooking_log: log, purchased_on: "2026-12-05", amount: 500)
      create(:purchase, user:, cooking_log: log, purchased_on: "2026-12-05", amount: 300)
      create(:purchase, user:, purchased_on: "2026-12-06", amount: 1000)

      get "/api/reports/monthly", as: :json

      expect(response).to have_http_status(:ok)
      # 作った記録の費用（180円）は足さない
      expect(rows.last).to eq("month" => "2026-12", "total" => 1800, "forCooking" => 800, "other" => 1000)
    end

    it "省くと今月までの6か月分を古い順に返し、買い物のない月も 0 で返す" do
      create(:purchase, user:, purchased_on: "2026-09-15", amount: 2000)

      get "/api/reports/monthly", as: :json

      expect(rows.pluck("month")).to eq %w[2026-07 2026-08 2026-09 2026-10 2026-11 2026-12]
      expect(rows.pluck("total")).to eq [ 0, 0, 2000, 0, 0, 0 ]
    end

    it "月の境目（月末と翌月の1日）を正しく分け、範囲の外は数えない" do
      create(:purchase, user:, purchased_on: "2026-10-31", amount: 100)
      create(:purchase, user:, purchased_on: "2026-11-01", amount: 200)
      create(:purchase, user:, purchased_on: "2026-11-30", amount: 300)
      create(:purchase, user:, purchased_on: "2026-12-01", amount: 400)

      get "/api/reports/monthly", params: { from: "2026-11", to: "2026-11" }

      expect(rows).to eq [ { "month" => "2026-11", "total" => 500, "forCooking" => 0, "other" => 500 } ]
    end

    it "from と to で期間を選べる。年をまたいでもよい" do
      create(:purchase, user:, purchased_on: "2026-01-10", amount: 700)

      get "/api/reports/monthly", params: { from: "2025-12", to: "2026-01" }

      expect(rows.pluck("month", "total")).to eq [ [ "2025-12", 0 ], [ "2026-01", 700 ] ]
    end

    it "ほかのユーザーの買い物は数えない" do
      create(:purchase, purchased_on: "2026-12-05", amount: 9999)

      get "/api/reports/monthly", as: :json

      expect(rows.last["total"]).to eq 0
    end

    it "形が違う・from が to より後・24か月を超えるときは 400" do
      [
        [ { from: "2026-13" }, "from" ],
        [ { to: "abc" }, "to" ],
        [ { from: "2026-12", to: "2026-11" }, "to" ],
        [ { from: "2024-12", to: "2026-12" }, "from" ]
      ].each do |params, field|
        get "/api/reports/monthly", params: params
        expect(response).to have_http_status(:bad_request), "#{params} で 400 にならなかった"
        expect(response.parsed_body["fieldErrors"].pluck("field")).to eq [ field ]
      end

      get "/api/reports/monthly", params: { from: "2025-01", to: "2026-12" }
      expect(response).to have_http_status(:ok)
      expect(rows.size).to eq 24
    end
  end
end
