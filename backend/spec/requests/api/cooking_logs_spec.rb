require "rails_helper"

RSpec.describe "作った記録（A-15〜A-19）", type: :request do
  let(:user) { create(:user) }
  let(:egg) { create(:ingredient, user:, name: "卵", purchase_quantity: 10, unit: "個", purchase_price: 250) }
  let(:omelette) { create(:recipe, user:, name: "オムライス", servings: 2, ingredient_rows: [ { ingredient: egg, quantity: 4 } ]) }
  let(:valid_params) do
    {
      recipeId: omelette.id, cookedOn: "2026-12-05", note: "卵がふわふわにできた",
      purchases: [
        { itemName: "鶏もも肉", store: "近所のスーパー", amount: 500 },
        { itemName: "ケチャップ", store: "近所のスーパー", amount: 300 }
      ]
    }
  end

  # 「今日」を 2026年12月6日（日本の時間）に止めて、未来の日付のチェックを確かめられるようにする
  around { |example| travel_to(Time.zone.local(2026, 12, 6, 8, 0)) { example.run } }

  it "ログインしていなければ 401" do
    get "/api/cooking-logs", as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログインしているとき" do
    before { sign_in(user) }

    describe "POST /api/cooking-logs" do
      it "料理名と費用をレシピからコピーし、買ったものと一緒に保存する（要件定義書 T-08）" do
        expect { post "/api/cooking-logs", params: valid_params, as: :json }
          .to change(CookingLog, :count).by(1).and change(Purchase, :count).by(2)

        expect(response).to have_http_status(:created)
        body = response.parsed_body
        expect(body).to include(
          "recipeId" => omelette.id, "recipeName" => "オムライス", "cookedOn" => "2026-12-05",
          "cost" => 100, "purchasedTotal" => 800, "note" => "卵がふわふわにできた"
        )
        expect(body["purchases"]).to match [
          { "id" => Integer, "purchasedOn" => "2026-12-05", "store" => "近所のスーパー", "itemName" => "鶏もも肉", "amount" => 500,
            "memo" => nil, "cookingLogId" => body["id"], "recipeName" => "オムライス" },
          include("itemName" => "ケチャップ", "amount" => 300)
        ]
      end

      it "買ったものは省ける" do
        post "/api/cooking-logs", params: valid_params.except(:purchases), as: :json

        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to include("purchasedTotal" => 0, "purchases" => [])
      end

      it "日本の時間で今日（朝8時。UTC ではまだ前の日）なら記録できる" do
        post "/api/cooking-logs", params: valid_params.merge(cookedOn: "2026-12-06"), as: :json
        expect(response).to have_http_status(:created)
      end

      it "あとで食材の値段やレシピの名前を変えても、記録の費用と料理名は変わらない" do
        post "/api/cooking-logs", params: valid_params, as: :json
        id = response.parsed_body["id"]

        egg.update!(purchase_price: 500)
        omelette.update!(name: "ふわふわオムライス")
        get "/api/cooking-logs/#{id}", as: :json

        expect(response.parsed_body).to include("recipeName" => "オムライス", "cost" => 100)
      end

      it "買ったもののどれかに誤りがあれば 400 で、作った記録も買ったものも保存しない" do
        params = valid_params.merge(purchases: [ { itemName: "鶏もも肉", amount: 500 }, { itemName: "", amount: -1 } ])

        post "/api/cooking-logs", params:, as: :json

        expect(response).to have_http_status(:bad_request)
        expect(CookingLog.count).to eq 0
        expect(Purchase.count).to eq 0
        expect(response.parsed_body["fieldErrors"].pluck("field")).to contain_exactly("purchases[1].itemName", "purchases[1].amount")
      end

      it "作った日がない・正しくない・未来なら 400" do
        {
          "" => "作った日を入力してください",
          "2026-02-30" => "作った日は正しい日付にしてください",
          "12/5" => "作った日は正しい日付にしてください",
          "2026-12-07" => "作った日に未来の日付は入れられません"
        }.each do |cooked_on, message|
          post "/api/cooking-logs", params: valid_params.merge(cookedOn: cooked_on), as: :json
          expect(response).to have_http_status(:bad_request), "#{cooked_on} で 400 にならなかった"
          expect(response.parsed_body["fieldErrors"]).to eq [ { "field" => "cookedOn", "message" => message } ]
        end
      end

      it "買ったものは20件まで" do
        purchases = Array.new(21) { |i| { itemName: "品#{i}", amount: 1 } }
        post "/api/cooking-logs", params: valid_params.merge(purchases:), as: :json

        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body["fieldErrors"]).to include("field" => "purchases", "message" => "買ったものは20件までにしてください")
      end

      it "ほかのユーザーのレシピや、ないレシピなら 400 で、保存しない" do
        others = create(:recipe)

        [ others.id, 0, nil ].each do |recipe_id|
          expect { post "/api/cooking-logs", params: valid_params.merge(recipeId: recipe_id), as: :json }
            .not_to change(CookingLog, :count)
          expect(response).to have_http_status(:bad_request)
          expect(response.parsed_body["fieldErrors"]).to eq [ { "field" => "recipeId", "message" => "レシピが見つかりません" } ]
        end
      end
    end

    describe "GET /api/cooking-logs" do
      before do
        log = create(:cooking_log, user:, recipe: omelette, cooked_on: "2026-12-05", cost: 180)
        create(:purchase, user:, cooking_log: log, amount: 500)
        create(:purchase, user:, cooking_log: log, amount: 300)
        create(:purchase, user:, amount: 1000) # 料理と関係のない買い物は、合計に入らない
        create(:cooking_log, user:, recipe: omelette, cooked_on: "2026-12-01", cost: 90)
        create(:cooking_log, user:, recipe: omelette, cooked_on: "2026-11-30", cost: 60)
        create(:cooking_log, cooked_on: "2026-12-03") # ほかのユーザーの記録
      end

      it "month を省くと今月の記録を、日付の新しい順に、買った額の合計と一緒に返す（要件定義書 F-11）" do
        get "/api/cooking-logs", as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to match [
          { "id" => Integer, "recipeId" => omelette.id, "recipeName" => "オムライス", "cookedOn" => "2026-12-05", "cost" => 180, "purchasedTotal" => 800 },
          include("cookedOn" => "2026-12-01", "purchasedTotal" => 0)
        ]
      end

      it "month で月を選べる" do
        get "/api/cooking-logs", params: { month: "2026-11" }
        expect(response.parsed_body.pluck("cookedOn")).to eq [ "2026-11-30" ]
      end

      it "month の形が違えば 400" do
        %w[2026-13 2026-1 202612 abc].each do |month|
          get "/api/cooking-logs", params: { month: }
          expect(response).to have_http_status(:bad_request), "#{month} で 400 にならなかった"
        end
      end

      it "記録が増えても、実行する SQL の数は増えない（N+1 にならない）" do
        count_queries = lambda do
          count = 0
          counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
          ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get "/api/cooking-logs", as: :json }
          count
        end

        before = count_queries.call
        3.times { create(:purchase, user:, cooking_log: create(:cooking_log, user:, recipe: omelette)) }

        expect(count_queries.call).to eq before
      end
    end

    describe "PUT /api/cooking-logs/:id" do
      let!(:log) { create(:cooking_log, user:, recipe: omelette, cooked_on: "2026-12-05", cost: 180) }

      it "作った日と感想だけを変える。レシピと費用は変わらない" do
        put "/api/cooking-logs/#{log.id}", params: { cookedOn: "2026-12-04", note: "  焦げた  ", recipeId: create(:recipe, user:).id, cost: 1 }, as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("cookedOn" => "2026-12-04", "note" => "焦げた", "recipeId" => omelette.id, "cost" => 180)
      end

      it "入力に誤りがあれば 400" do
        put "/api/cooking-logs/#{log.id}", params: { cookedOn: "2026-12-31" }, as: :json
        expect(response).to have_http_status(:bad_request)
      end
    end

    describe "DELETE /api/cooking-logs/:id" do
      it "消すと 204。買ったものは消さず、結びつきだけを外す" do
        log = create(:cooking_log, user:, recipe: omelette)
        purchase = create(:purchase, user:, cooking_log: log)

        delete "/api/cooking-logs/#{log.id}", as: :json

        expect(response).to have_http_status(:no_content)
        expect(CookingLog.exists?(log.id)).to be false
        expect(purchase.reload.cooking_log_id).to be_nil
      end
    end

    it "レシピを消しても、作った記録は料理名とともに残る" do
      log = create(:cooking_log, user:, recipe: omelette, recipe_name: "オムライス")

      delete "/api/recipes/#{omelette.id}", as: :json
      get "/api/cooking-logs/#{log.id}", as: :json

      expect(response.parsed_body).to include("recipeId" => nil, "recipeName" => "オムライス")
    end

    # ほかのユーザーの記録は「ない」として扱う（要件定義書 T-11）
    it "ほかのユーザーの記録は、見る・変える・消すのどれも 404 で、中身は変わらない" do
      others = create(:cooking_log, note: "ほかの人の感想")

      get "/api/cooking-logs/#{others.id}", as: :json
      expect(response).to have_http_status(:not_found)
      put "/api/cooking-logs/#{others.id}", params: { cookedOn: "2026-12-01", note: "書き換え" }, as: :json
      expect(response).to have_http_status(:not_found)
      delete "/api/cooking-logs/#{others.id}", as: :json
      expect(response).to have_http_status(:not_found)

      expect(CookingLog.find(others.id).note).to eq "ほかの人の感想"
    end
  end
end
