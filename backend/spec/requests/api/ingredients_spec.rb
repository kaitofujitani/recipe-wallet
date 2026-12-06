require "rails_helper"

RSpec.describe "食材（A-05〜A-08）", type: :request do
  let(:user) { create(:user) }
  let(:valid_params) { { name: "卵", purchaseQuantity: 10, unit: "個", purchasePrice: 250 } }

  describe "ログインしていないとき" do
    it "どの操作も 401" do
      ingredient = create(:ingredient)

      get "/api/ingredients", as: :json
      expect(response).to have_http_status(:unauthorized)
      post "/api/ingredients", params: valid_params, as: :json
      expect(response).to have_http_status(:unauthorized)
      put "/api/ingredients/#{ingredient.id}", params: valid_params, as: :json
      expect(response).to have_http_status(:unauthorized)
      delete "/api/ingredients/#{ingredient.id}", as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end

  context "ログインしているとき" do
    before { sign_in(user) }

    describe "GET /api/ingredients" do
      it "自分の食材だけを、名前の順に返す。1単位あたりの値段も返す" do
        create(:ingredient, user:, name: "にんじん", purchase_quantity: 3, unit: "本", purchase_price: 100)
        create(:ingredient, user:, name: "あぶら", purchase_quantity: 1000, unit: "ml", purchase_price: 230)
        create(:ingredient, name: "ほかの人の食材")

        get "/api/ingredients", as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to match [
          { "id" => Integer, "name" => "あぶら", "purchaseQuantity" => 1000, "unit" => "ml",
            "purchasePrice" => 230, "unitPrice" => 0.23 },
          { "id" => Integer, "name" => "にんじん", "purchaseQuantity" => 3, "unit" => "本",
            "purchasePrice" => 100, "unitPrice" => 33.33 }
        ]
      end

      it "食材がなければ空の配列" do
        get "/api/ingredients", as: :json
        expect(response.parsed_body).to eq []
      end
    end

    describe "POST /api/ingredients" do
      it "登録すると 201 で食材を返す" do
        expect { post "/api/ingredients", params: valid_params, as: :json }
          .to change { user.ingredients.count }.by(1)

        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to include("name" => "卵", "purchaseQuantity" => 10, "unitPrice" => 25)
      end

      it "小数の量も登録できる" do
        post "/api/ingredients", params: valid_params.merge(purchaseQuantity: 0.5), as: :json

        expect(response).to have_http_status(:created)
        expect(response.parsed_body["purchaseQuantity"]).to eq 0.5
      end

      it "入力に誤りがあれば 400。項目名は camelCase で返す" do
        post "/api/ingredients", params: { name: "", purchaseQuantity: 0, unit: "個", purchasePrice: -1 }, as: :json

        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body["fieldErrors"].pluck("field")).to contain_exactly("name", "purchaseQuantity", "purchasePrice")
      end

      it "自分の食材に同じ名前があれば 409" do
        create(:ingredient, user:, name: "卵")

        post "/api/ingredients", params: valid_params, as: :json

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body).to include("code" => "CONFLICT", "message" => "同じ名前の食材があります")
      end

      it "ほかのユーザーが同じ名前の食材を持っていても登録できる" do
        create(:ingredient, name: "卵")

        post "/api/ingredients", params: valid_params, as: :json

        expect(response).to have_http_status(:created)
      end
    end

    describe "PUT /api/ingredients/:id" do
      let!(:ingredient) { create(:ingredient, user:, name: "卵") }

      it "書き換えると 200 で食材を返す" do
        put "/api/ingredients/#{ingredient.id}", params: valid_params.merge(purchasePrice: 300), as: :json

        expect(response).to have_http_status(:ok)
        expect(ingredient.reload.purchase_price).to eq 300
      end

      it "名前を変えずに保存しても 409 にしない" do
        put "/api/ingredients/#{ingredient.id}", params: valid_params, as: :json
        expect(response).to have_http_status(:ok)
      end

      it "自分のほかの食材と同じ名前にすると 409" do
        create(:ingredient, user:, name: "牛乳")

        put "/api/ingredients/#{ingredient.id}", params: valid_params.merge(name: "牛乳"), as: :json

        expect(response).to have_http_status(:conflict)
      end

      it "送らなかった項目は空として扱うので 400（PUT は全体を書き換える）" do
        put "/api/ingredients/#{ingredient.id}", params: { name: "卵" }, as: :json

        expect(response).to have_http_status(:bad_request)
        expect(ingredient.reload.unit).to eq "個"
      end
    end

    describe "DELETE /api/ingredients/:id" do
      it "消すと 204" do
        ingredient = create(:ingredient, user:)

        delete "/api/ingredients/#{ingredient.id}", as: :json

        expect(response).to have_http_status(:no_content)
        expect(Ingredient.exists?(ingredient.id)).to be false
      end

      it "レシピで使われていれば 409 で、使っているレシピを料理名の順に返す" do
        ingredient = create(:ingredient, user:, name: "卵")
        create(:recipe, user:, name: "プリン", ingredient_rows: [ { ingredient:, quantity: 2 } ])
        create(:recipe, user:, name: "オムライス", ingredient_rows: [ { ingredient:, quantity: 3 } ])

        delete "/api/ingredients/#{ingredient.id}", as: :json

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body).to match(
          "code" => "CONFLICT",
          "message" => "この食材はレシピで使われているため削除できません",
          "recipes" => [ { "id" => Integer, "name" => "オムライス" }, { "id" => Integer, "name" => "プリン" } ]
        )
        expect(Ingredient.exists?(ingredient.id)).to be true
      end

      it "ない ID なら 404" do
        delete "/api/ingredients/0", as: :json

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body["code"]).to eq "NOT_FOUND"
      end
    end

    # ほかのユーザーのデータは「ない」として扱う（データベース設計書 5章、要件定義書 T-11）
    describe "ほかのユーザーの食材" do
      let!(:others) { create(:ingredient, name: "ほかの人の卵", purchase_price: 250) }

      it "変えようとすると 404 で、中身は変わらない" do
        put "/api/ingredients/#{others.id}", params: valid_params.merge(purchasePrice: 1), as: :json

        expect(response).to have_http_status(:not_found)
        expect(others.reload.purchase_price).to eq 250
      end

      it "消そうとすると 404 で、消えない" do
        delete "/api/ingredients/#{others.id}", as: :json

        expect(response).to have_http_status(:not_found)
        expect(Ingredient.exists?(others.id)).to be true
      end
    end
  end
end
