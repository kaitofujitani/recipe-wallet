require "rails_helper"

RSpec.describe "家にある食材から探す（A-14）", type: :request do
  let(:user) { create(:user) }
  let(:egg) { create(:ingredient, user:, name: "卵", purchase_quantity: 10, unit: "個", purchase_price: 250) }
  let(:onion) { create(:ingredient, user:, name: "玉ねぎ", purchase_quantity: 3, unit: "個", purchase_price: 150) }
  let(:ketchup) { create(:ingredient, user:, name: "ケチャップ", purchase_quantity: 500, unit: "g", purchase_price: 200) }
  let(:milk) { create(:ingredient, user:, name: "牛乳") }

  def search(*ingredients)
    get "/api/recipes/by-ingredients", params: { ingredientIds: ingredients.map(&:id).join(",") }
  end

  it "ログインしていなければ 401" do
    get "/api/recipes/by-ingredients", params: { ingredientIds: "1" }
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログインしているとき" do
    before { sign_in(user) }

    it "足りない材料が少ない順に、足りない材料の名前と一緒に返す（要件定義書 T-07）" do
      omelette = create(:recipe, user:, name: "オムライス", servings: 2,
                                 ingredient_rows: [ { ingredient: egg, quantity: 4 }, { ingredient: onion, quantity: 1 }, { ingredient: ketchup, quantity: 50 } ])
      tamagoyaki = create(:recipe, user:, name: "卵焼き", servings: 1, ingredient_rows: [ { ingredient: egg, quantity: 2 } ])

      search(egg, onion)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq [
        { "id" => tamagoyaki.id, "name" => "卵焼き", "costPerServing" => 50,
          "totalIngredients" => 1, "missingCount" => 0, "missing" => [] },
        { "id" => omelette.id, "name" => "オムライス", "costPerServing" => 85,
          "totalIngredients" => 3, "missingCount" => 1, "missing" => [ { "ingredientId" => ketchup.id, "name" => "ケチャップ" } ] }
      ]
    end

    it "足りない数が同じなら料理名の順" do
      create(:recipe, user:, name: "茶碗蒸し", ingredient_rows: [ { ingredient: egg, quantity: 1 }, { ingredient: milk, quantity: 100 } ])
      create(:recipe, user:, name: "オムレツ", ingredient_rows: [ { ingredient: egg, quantity: 2 }, { ingredient: onion, quantity: 1 } ])

      search(egg)

      expect(response.parsed_body.pluck("name")).to eq %w[オムレツ 茶碗蒸し]
    end

    it "選んだ食材を1つも使わないレシピと、ほかのユーザーのレシピは出さない" do
      create(:recipe, user:, name: "ホットミルク", ingredient_rows: [ { ingredient: milk, quantity: 200 } ])
      others_egg = create(:ingredient, name: "卵")
      create(:recipe, user: others_egg.user, name: "ほかの人の卵焼き", ingredient_rows: [ { ingredient: others_egg, quantity: 2 } ])
      create(:recipe, user:, name: "卵焼き", ingredient_rows: [ { ingredient: egg, quantity: 2 } ])

      search(egg, others_egg)

      expect(response.parsed_body.pluck("name")).to eq [ "卵焼き" ]
    end

    it "足りない材料は、レシピの材料の並び順で返す" do
      create(:recipe, user:, name: "オムライス",
                      ingredient_rows: [ { ingredient: ketchup, quantity: 50 }, { ingredient: egg, quantity: 4 }, { ingredient: onion, quantity: 1 } ])

      search(egg)

      expect(response.parsed_body.first["missing"].pluck("name")).to eq %w[ケチャップ 玉ねぎ]
    end

    it "レシピが増えても、実行する SQL の数は増えない（N+1 にならない）" do
      count_queries = lambda do
        count = 0
        counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
        ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { search(egg) }
        count
      end

      create(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 1 } ])
      one_recipe = count_queries.call
      3.times { create(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 1 }, { ingredient: onion, quantity: 1 } ]) }

      expect(count_queries.call).to eq one_recipe
    end

    it "ingredientIds が空・数でないときは 400" do
      [ {}, { ingredientIds: "" }, { ingredientIds: "1,abc" }, { ingredientIds: "0" }, { ingredientIds: "1,,2" } ].each do |params|
        get "/api/recipes/by-ingredients", params: params
        expect(response).to have_http_status(:bad_request), "#{params} で 400 にならなかった"
        expect(response.parsed_body["fieldErrors"]).to eq [ { "field" => "ingredientIds", "message" => "家にある食材を1つ以上選んでください" } ]
      end
    end

    it "/api/recipes/:id の詳細と取り違えない" do
      search(egg)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq []
    end
  end
end
