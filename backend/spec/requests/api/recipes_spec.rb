require "rails_helper"

RSpec.describe "レシピ（A-09〜A-13）", type: :request do
  let(:user) { create(:user) }
  let(:egg) { create(:ingredient, user:, name: "卵", purchase_quantity: 10, unit: "個", purchase_price: 250) }
  let(:onion) { create(:ingredient, user:, name: "玉ねぎ", purchase_quantity: 3, unit: "個", purchase_price: 150) }
  let(:valid_params) do
    {
      name: "オムライス", category: "dish", servings: 2, instructions: "1. 玉ねぎを切る",
      ingredients: [ { ingredientId: egg.id, quantity: 4 }, { ingredientId: onion.id, quantity: 1 } ]
    }
  end

  it "ログインしていなければ 401" do
    get "/api/recipes", as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログインしているとき" do
    before { sign_in(user) }

    describe "GET /api/recipes" do
      it "自分のレシピだけを、料理名の順に、費用と一緒に返す" do
        create(:recipe, user:, name: "卵焼き", servings: 1, ingredient_rows: [ { ingredient: egg, quantity: 2 } ])
        create(:recipe, user:, name: "オムライス", servings: 2, ingredient_rows: [ { ingredient: egg, quantity: 4 } ])
        create(:recipe, name: "ほかの人のレシピ")

        get "/api/recipes", as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to match [
          { "id" => Integer, "name" => "オムライス", "category" => "dish", "servings" => 2, "totalCost" => 100, "costPerServing" => 50 },
          { "id" => Integer, "name" => "卵焼き", "category" => "dish", "servings" => 1, "totalCost" => 50, "costPerServing" => 50 }
        ]
      end

      it "レシピが増えても、実行する SQL の数は増えない（N+1 にならない）" do
        count_queries = lambda do
          count = 0
          counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
          ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get "/api/recipes", as: :json }
          count
        end

        create(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 1 } ])
        one_recipe = count_queries.call
        3.times { create(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 1 }, { ingredient: onion, quantity: 1 } ]) }

        expect(count_queries.call).to eq one_recipe
      end

      describe "検索（要件定義書 T-06）" do
        before do
          milk = create(:ingredient, user:, name: "牛乳")
          create(:recipe, user:, name: "オムライス", category: "dish", ingredient_rows: [ { ingredient: egg, quantity: 2 } ])
          create(:recipe, user:, name: "プリン", category: "sweets", ingredient_rows: [ { ingredient: egg, quantity: 2 }, { ingredient: milk, quantity: 200 } ])
          create(:recipe, user:, name: "ホットミルク", category: "other", ingredient_rows: [ { ingredient: milk, quantity: 200 } ])
        end

        def names = response.parsed_body.pluck("name")

        it "料理名で探せる" do
          get "/api/recipes", params: { q: "オム" }
          expect(names).to eq [ "オムライス" ]
        end

        it "材料の名前でも探せる" do
          get "/api/recipes", params: { q: "卵" }
          expect(names).to eq %w[オムライス プリン]
        end

        it "ひらがなで入れても、カタカナの料理名が見つかる" do
          get "/api/recipes", params: { q: "ぷりん" }
          expect(names).to eq [ "プリン" ]
        end

        it "カテゴリで絞り込める。文字と組み合わせられる" do
          get "/api/recipes", params: { category: "sweets" }
          expect(names).to eq [ "プリン" ]

          get "/api/recipes", params: { q: "牛乳", category: "other" }
          expect(names).to eq [ "ホットミルク" ]
        end

        it "% や _ は、ふつうの文字として探す" do
          get "/api/recipes", params: { q: "%" }
          expect(names).to eq []
        end

        it "決まっていないカテゴリは 400" do
          get "/api/recipes", params: { category: "drink" }
          expect(response).to have_http_status(:bad_request)
        end
      end
    end

    describe "GET /api/recipes/:id" do
      it "材料を並び順に、材料ごとの費用と一緒に返す" do
        recipe = create(:recipe, user:, name: "オムライス", servings: 2, instructions: "1. 玉ねぎを切る",
                                 ingredient_rows: [ { ingredient: onion, quantity: 1 }, { ingredient: egg, quantity: 4 } ])

        get "/api/recipes/#{recipe.id}", as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "id" => recipe.id, "name" => "オムライス", "category" => "dish", "servings" => 2,
          "instructions" => "1. 玉ねぎを切る",
          "ingredients" => [
            { "ingredientId" => onion.id, "name" => "玉ねぎ", "quantity" => 1.0, "unit" => "個", "cost" => 50 },
            { "ingredientId" => egg.id, "name" => "卵", "quantity" => 4.0, "unit" => "個", "cost" => 100 }
          ],
          "totalCost" => 150, "costPerServing" => 75
        )
      end

      it "料理名に HTML を入れても、そのままの文字で返す（要件定義書 T-13）" do
        recipe = create(:recipe, user:, name: "<b>太字</b>", ingredient_rows: [ { ingredient: egg, quantity: 1 } ])

        get "/api/recipes/#{recipe.id}", as: :json

        expect(response.parsed_body["name"]).to eq "<b>太字</b>"
      end
    end

    describe "POST /api/recipes" do
      it "登録すると 201 で詳細を返す。卵2個・2人分なら 50円・1人分 25円（要件定義書 T-04）" do
        post "/api/recipes", params: valid_params.merge(ingredients: [ { ingredientId: egg.id, quantity: 2 } ]), as: :json

        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to include("name" => "オムライス", "totalCost" => 50, "costPerServing" => 25)
      end

      it "材料は送った順に保存する" do
        post "/api/recipes", params: valid_params, as: :json

        expect(response.parsed_body["ingredients"].pluck("name")).to eq %w[卵 玉ねぎ]
      end

      it "入力に誤りがあれば 400。量のエラーは何行目かがわかる" do
        post "/api/recipes", params: valid_params.merge(name: "", ingredients: [ { ingredientId: egg.id, quantity: 0 } ]), as: :json

        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body["fieldErrors"].pluck("field")).to contain_exactly("name", "ingredients[0].quantity")
      end

      it "材料がなければ 400" do
        post "/api/recipes", params: valid_params.except(:ingredients), as: :json

        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body["fieldErrors"]).to include("field" => "ingredients", "message" => "材料を1つ以上入れてください")
      end

      it "ほかのユーザーの食材や、ない食材を材料にすると 400 で、保存しない" do
        others = create(:ingredient)

        [ others.id, 0 ].each do |ingredient_id|
          expect do
            post "/api/recipes", params: valid_params.merge(ingredients: [ { ingredientId: ingredient_id, quantity: 1 } ]), as: :json
          end.not_to change(Recipe, :count)
          expect(response).to have_http_status(:bad_request)
        end
      end

      it "同じ食材を2回入れると 400" do
        post "/api/recipes", params: valid_params.merge(ingredients: [ { ingredientId: egg.id, quantity: 1 }, { ingredientId: egg.id, quantity: 2 } ]), as: :json

        expect(response).to have_http_status(:bad_request)
      end
    end

    describe "PUT /api/recipes/:id" do
      let!(:recipe) { create(:recipe, user:, name: "卵焼き", ingredient_rows: [ { ingredient: egg, quantity: 2 } ]) }

      it "書き換えると 200。材料は送ったものに入れ替わる" do
        put "/api/recipes/#{recipe.id}", params: valid_params.merge(ingredients: [ { ingredientId: onion.id, quantity: 3 } ]), as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["name"]).to eq "オムライス"
        expect(response.parsed_body["ingredients"].pluck("name")).to eq [ "玉ねぎ" ]
        expect(RecipeIngredient.where(recipe_id: recipe.id).count).to eq 1
      end

      it "入力に誤りがあれば 400 で、材料も変わらない" do
        put "/api/recipes/#{recipe.id}", params: valid_params.merge(servings: 0), as: :json

        expect(response).to have_http_status(:bad_request)
        expect(Recipe.find(recipe.id).recipe_ingredients.map(&:ingredient_id)).to eq [ egg.id ]
      end
    end

    describe "DELETE /api/recipes/:id" do
      it "消すと 204。材料も消える" do
        recipe = create(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 2 } ])

        delete "/api/recipes/#{recipe.id}", as: :json

        expect(response).to have_http_status(:no_content)
        expect(Recipe.exists?(recipe.id)).to be false
        expect(RecipeIngredient.where(recipe_id: recipe.id)).to be_empty
      end
    end

    # ほかのユーザーのレシピは「ない」として扱う（要件定義書 T-11）
    describe "ほかのユーザーのレシピ" do
      let!(:others) { create(:recipe, name: "ほかの人のレシピ") }

      it "見る・変える・消すのどれも 404 で、中身は変わらない" do
        get "/api/recipes/#{others.id}", as: :json
        expect(response).to have_http_status(:not_found)

        put "/api/recipes/#{others.id}", params: valid_params, as: :json
        expect(response).to have_http_status(:not_found)

        delete "/api/recipes/#{others.id}", as: :json
        expect(response).to have_http_status(:not_found)

        expect(Recipe.find(others.id).name).to eq "ほかの人のレシピ"
      end
    end
  end
end
