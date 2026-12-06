require "rails_helper"

# 日本語の文字の扱い（データベース設計書 1章）
RSpec.describe "MySQL での日本語の扱い", type: :model do
  let(:user) { create(:user) }

  it "読み出した日本語は UTF-8 の文字列になる" do
    ingredient = create(:ingredient, user:, name: "たまご")
    name = Ingredient.find(ingredient.id).name

    expect(name.encoding).to eq Encoding::UTF_8
    expect(name).to eq "たまご"
  end

  it "ひらがなとカタカナは同じ文字として比べる（「たまご」で「タマゴ」も見つかる）" do
    create(:ingredient, user:, name: "タマゴ")
    expect(user.ingredients.where(name: "たまご")).to exist
  end

  it "濁点・半濁点が違う文字は別の文字として比べる（「は」と「ぱ」は違う）" do
    create(:ingredient, user:, name: "はん")
    expect(user.ingredients.where(name: "ぱん")).not_to exist
  end
end
