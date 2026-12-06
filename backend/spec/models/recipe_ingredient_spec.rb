require "rails_helper"

RSpec.describe RecipeIngredient, type: :model do
  it "材料の費用は 値段 × 使う量 ÷ 買った量" do
    egg = build(:ingredient, purchase_quantity: 10, purchase_price: 250)
    expect(build(:recipe_ingredient, ingredient: egg, quantity: 2).exact_cost).to eq 50
  end

  it "使う量は0より大きく、小数2桁まで" do
    [ 0, -1, "0.555" ].each do |quantity|
      expect(build(:recipe_ingredient, quantity:)).not_to be_valid, "#{quantity} が通ってしまった"
    end
    expect(build(:recipe_ingredient, quantity: "0.25")).to be_valid
  end
end
