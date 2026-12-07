require "rails_helper"

RSpec.describe "買い物の記録（A-20〜A-23）", type: :request do
  let(:user) { create(:user) }
  let(:log) { create(:cooking_log, user:, recipe_name: "オムライス", cooked_on: "2026-12-05") }
  let(:valid_params) { { purchasedOn: "2026-12-05", store: "近所のスーパー", itemName: "まとめ買い", amount: 1000, memo: nil, cookingLogId: nil } }

  # 「今日」を 2026年12月6日（日本の時間）に止める
  around { |example| travel_to(Time.zone.local(2026, 12, 6, 8, 0)) { example.run } }

  it "ログインしていなければ 401" do
    get "/api/purchases", as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログインしているとき" do
    before { sign_in(user) }

    describe "GET /api/purchases" do
      before do
        create(:purchase, user:, cooking_log: log, purchased_on: "2026-12-05", item_name: "鶏もも肉", store: "近所のスーパー", amount: 500)
        create(:purchase, user:, purchased_on: "2026-12-06", item_name: "まとめ買い", amount: 1000)
        create(:purchase, user:, purchased_on: "2026-11-30", item_name: "先月の買い物")
        create(:purchase, purchased_on: "2026-12-06", item_name: "ほかの人の買い物")
      end

      it "month を省くと今月の買い物を、日付の新しい順に、結びつく料理名と一緒に返す（要件定義書 T-09）" do
        get "/api/purchases", as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to match [
          { "id" => Integer, "purchasedOn" => "2026-12-06", "store" => nil, "itemName" => "まとめ買い", "amount" => 1000,
            "memo" => nil, "cookingLogId" => nil, "recipeName" => nil },
          include("itemName" => "鶏もも肉", "cookingLogId" => log.id, "recipeName" => "オムライス")
        ]
      end

      it "month で月を選べる。形が違えば 400" do
        get "/api/purchases", params: { month: "2026-11" }
        expect(response.parsed_body.pluck("itemName")).to eq [ "先月の買い物" ]

        get "/api/purchases", params: { month: "2026-13" }
        expect(response).to have_http_status(:bad_request)
      end

      it "買い物が増えても、実行する SQL の数は増えない（N+1 にならない）" do
        count_queries = lambda do
          count = 0
          counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
          ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get "/api/purchases", as: :json }
          count
        end

        before = count_queries.call
        3.times { create(:purchase, user:, cooking_log: create(:cooking_log, user:)) }

        expect(count_queries.call).to eq before
      end
    end

    describe "POST /api/purchases" do
      it "料理と関係のない買い物を記録できる（要件定義書 T-09）" do
        post "/api/purchases", params: valid_params, as: :json

        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to include("itemName" => "まとめ買い", "amount" => 1000, "cookingLogId" => nil, "recipeName" => nil)
      end

      it "自分の作った記録と結びつけられる" do
        post "/api/purchases", params: valid_params.merge(cookingLogId: log.id), as: :json

        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to include("cookingLogId" => log.id, "recipeName" => "オムライス")
      end

      it "ほかのユーザーの作った記録・ない記録・数でない値と結びつけようとすると 400 で、保存しない" do
        [ create(:cooking_log).id, 0, "abc" ].each do |cooking_log_id|
          expect { post "/api/purchases", params: valid_params.merge(cookingLogId: cooking_log_id), as: :json }
            .not_to change(Purchase, :count)
          expect(response).to have_http_status(:bad_request), "#{cooking_log_id} で 400 にならなかった"
          expect(response.parsed_body["fieldErrors"]).to eq [ { "field" => "cookingLogId", "message" => "作った記録が見つかりません" } ]
        end
      end

      it "入力に誤りがあれば 400 で、項目ごとの理由を返す" do
        post "/api/purchases", params: { purchasedOn: "2026-12-07", itemName: "", amount: -1 }, as: :json

        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body["fieldErrors"].pluck("field")).to contain_exactly("purchasedOn", "itemName", "amount")
      end
    end

    describe "PUT /api/purchases/:id" do
      let!(:purchase) { create(:purchase, user:, cooking_log: log, item_name: "鶏もも肉", amount: 500, memo: "特売") }

      it "全体を書き換える。cookingLogId を送らなければ結びつきが外れる" do
        put "/api/purchases/#{purchase.id}", params: { purchasedOn: "2026-12-04", itemName: "鶏むね肉", amount: 400 }, as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("purchasedOn" => "2026-12-04", "itemName" => "鶏むね肉", "amount" => 400,
                                                "store" => nil, "memo" => nil, "cookingLogId" => nil)
      end

      it "作った記録の「買った額」も変わる（F-11）" do
        put "/api/purchases/#{purchase.id}", params: valid_params.merge(amount: 700, cookingLogId: log.id), as: :json
        get "/api/cooking-logs/#{log.id}", as: :json

        expect(response.parsed_body["purchasedTotal"]).to eq 700
      end
    end

    describe "DELETE /api/purchases/:id" do
      it "消すと 204" do
        purchase = create(:purchase, user:)

        delete "/api/purchases/#{purchase.id}", as: :json

        expect(response).to have_http_status(:no_content)
        expect(Purchase.exists?(purchase.id)).to be false
      end
    end

    # ほかのユーザーの買い物は「ない」として扱う（要件定義書 T-11）
    it "ほかのユーザーの買い物は、変える・消すのどちらも 404 で、中身は変わらない" do
      others = create(:purchase, item_name: "ほかの人の買い物")

      put "/api/purchases/#{others.id}", params: valid_params, as: :json
      expect(response).to have_http_status(:not_found)
      delete "/api/purchases/#{others.id}", as: :json
      expect(response).to have_http_status(:not_found)

      expect(Purchase.find(others.id).item_name).to eq "ほかの人の買い物"
    end
  end
end
