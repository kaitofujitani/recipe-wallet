require "rails_helper"

RSpec.describe Recipe, type: :model do
  let(:user) { create(:user) }
  let(:egg) { create(:ingredient, user:, name: "卵", purchase_quantity: 10, purchase_price: 250) }

  describe "費用（データベース設計書 4.2）" do
    it "卵を2個使う2人分のレシピは、全体 50円・1人分 25円（要件定義書 T-04）" do
      recipe = create(:recipe, user:, servings: 2, ingredient_rows: [ { ingredient: egg, quantity: 2 } ])

      expect(recipe.total_cost).to eq 50
      expect(recipe.cost_per_serving).to eq 25
    end

    it "材料ごとには四捨五入せず、合計してから1回だけ四捨五入する" do
      # 1つ 0.4円の材料が3つ → 材料ごとに丸めると 0円、合計してから丸めると 1円（1.2円）
      rows = %w[塩 こしょう 砂糖].map do |name|
        { ingredient: create(:ingredient, user:, name:, purchase_quantity: 1000, purchase_price: 400), quantity: 1 }
      end
      recipe = create(:recipe, user:, servings: 1, ingredient_rows: rows)

      expect(recipe.recipe_ingredients.map(&:cost)).to eq [ 0, 0, 0 ]
      expect(recipe.total_cost).to eq 1
    end

    it "1人分は、四捨五入する前の全体の費用を人数で割ってから四捨五入する" do
      # 全体 100.6円・2人分 → 50.3 → 50円。先に丸めた 101円 ÷ 2 = 50.5 → 51円 にはしない
      # 全体 101円・2人分 → 50.5 → 51円（0.5 は切り上げる）
      flour = create(:ingredient, user:, name: "小麦粉", purchase_quantity: 1000, purchase_price: 1006)
      recipe = create(:recipe, user:, servings: 2, ingredient_rows: [ { ingredient: flour, quantity: 100 } ])
      expect(recipe.total_cost).to eq 101
      expect(recipe.cost_per_serving).to eq 50

      butter = create(:ingredient, user:, name: "バター", purchase_quantity: 1, purchase_price: 101)
      recipe = create(:recipe, user:, servings: 2, ingredient_rows: [ { ingredient: butter, quantity: 1 } ])
      expect(recipe.cost_per_serving).to eq 51
    end

    it "食材の値段を変えると、新しい値段で計算し直す" do
      recipe = create(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 2 } ])
      egg.update!(purchase_price: 300)

      expect(Recipe.find(recipe.id).total_cost).to eq 60
    end
  end

  describe "入力のチェック" do
    it "料理名・カテゴリ・何人分かのきまり" do
      recipe = build(:recipe, user:, name: " ", category: "drink", servings: 100,
                              ingredient_rows: [ { ingredient: egg, quantity: 1 } ])

      expect(recipe).not_to be_valid
      expect(recipe.errors[:name]).to include "料理名を入力してください"
      expect(recipe.errors[:category]).to include "カテゴリを選んでください"
      expect(recipe.errors[:servings]).to include "何人分かは1〜99の整数にしてください"
    end

    it "料理名は100文字まで、作り方は10,000文字まで" do
      rows = [ { ingredient: egg, quantity: 1 } ]
      expect(build(:recipe, user:, name: "あ" * 100, instructions: "あ" * 10_000, ingredient_rows: rows)).to be_valid
      expect(build(:recipe, user:, name: "あ" * 101, ingredient_rows: rows)).not_to be_valid
      expect(build(:recipe, user:, instructions: "あ" * 10_001, ingredient_rows: rows)).not_to be_valid
    end

    it "作り方が空白だけなら、空として保存する" do
      recipe = create(:recipe, user:, instructions: "  ", ingredient_rows: [ { ingredient: egg, quantity: 1 } ])
      expect(recipe.reload.instructions).to be_nil
    end

    it "材料が0件・51件はエラー" do
      expect(build(:recipe, user:).tap { |r| r.replace_ingredients([]) }).not_to be_valid

      rows = Array.new(51) { |i| { ingredient: create(:ingredient, user:, name: "食材#{i}"), quantity: 1 } }
      recipe = build(:recipe, user:, ingredient_rows: rows)
      expect(recipe).not_to be_valid
      expect(recipe.errors[:ingredients]).to include "材料は50件までにしてください"
    end

    it "同じ食材を2回入れるとエラー" do
      recipe = build(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 1 }, { ingredient: egg, quantity: 2 } ])

      expect(recipe).not_to be_valid
      expect(recipe.errors[:ingredients]).to include "同じ食材を2回入れることはできません"
    end

    it "ほかのユーザーの食材は材料にできない" do
      others = create(:ingredient)
      recipe = build(:recipe, user:, ingredient_rows: [ { ingredient: others, quantity: 1 } ])

      expect(recipe).not_to be_valid
      expect(recipe.errors[:ingredients]).to include "材料に選んだ食材が見つかりません"
    end

    it "量のエラーは、何行目かがわかる名前で返す" do
      milk = create(:ingredient, user:, name: "牛乳")
      recipe = build(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 1 }, { ingredient: milk, quantity: 0 } ])

      expect(recipe).not_to be_valid
      expect(recipe.errors[:"ingredients[1].quantity"]).to be_present
    end
  end

  describe "材料の入れ替え" do
    it "古い材料を消して、送った順に入れ直す" do
      milk = create(:ingredient, user:, name: "牛乳")
      recipe = create(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 1 } ])

      recipe.replace_ingredients([ { ingredient: milk, quantity: 200 }, { ingredient: egg, quantity: 3 } ])
      recipe.save!

      rows = Recipe.find(recipe.id).recipe_ingredients
      expect(rows.map { |row| [ row.ingredient.name, row.quantity, row.sort_order ] }).to eq [ [ "牛乳", 200, 0 ], [ "卵", 3, 1 ] ]
    end

    it "入れ直しの途中で失敗したら、レシピの変更も取り消す" do
      recipe = create(:recipe, user:, name: "前の名前", ingredient_rows: [ { ingredient: egg, quantity: 1 } ])
      recipe.name = "新しい名前"
      recipe.replace_ingredients([ { ingredient: egg, quantity: 1 } ])
      allow(RecipeIngredient).to receive(:where).and_raise(ActiveRecord::StatementInvalid, "失敗")

      expect { recipe.save }.to raise_error(ActiveRecord::StatementInvalid)
      expect(Recipe.find(recipe.id).name).to eq "前の名前"
    end
  end

  it "レシピを消すと材料も消える。食材は残る" do
    recipe = create(:recipe, user:, ingredient_rows: [ { ingredient: egg, quantity: 1 } ])
    recipe.destroy!

    expect(RecipeIngredient.where(recipe_id: recipe.id)).to be_empty
    expect(Ingredient.exists?(egg.id)).to be true
  end
end
