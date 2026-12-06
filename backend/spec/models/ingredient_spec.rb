require "rails_helper"

RSpec.describe Ingredient, type: :model do
  it "正しい値なら登録できる" do
    expect(build(:ingredient)).to be_valid
  end

  it "名前と単位は、前後の空白を取り除いて保存する" do
    ingredient = create(:ingredient, name: "  卵 ", unit: " 個 ")
    expect(ingredient.reload).to have_attributes(name: "卵", unit: "個")
  end

  describe "名前" do
    it "空白だけは登録できない" do
      ingredient = build(:ingredient, name: "   ")
      expect(ingredient).not_to be_valid
      expect(ingredient.errors[:name]).to include "食材の名前を入力してください"
    end

    it "50文字まで登録でき、51文字は登録できない" do
      expect(build(:ingredient, name: "あ" * 50)).to be_valid
      expect(build(:ingredient, name: "あ" * 51)).not_to be_valid
    end
  end

  describe "単位" do
    it "10文字まで登録でき、11文字は登録できない" do
      expect(build(:ingredient, unit: "g" * 10)).to be_valid
      expect(build(:ingredient, unit: "g" * 11)).not_to be_valid
    end
  end

  describe "買った量" do
    it "0.01 と 99,999,999.99 は登録できる" do
      expect(build(:ingredient, purchase_quantity: "0.01")).to be_valid
      expect(build(:ingredient, purchase_quantity: "99999999.99")).to be_valid
    end

    it "0・マイナス・上限を超える値・数でないものは登録できない" do
      [ 0, -1, "100000000", "abc" ].each do |quantity|
        expect(build(:ingredient, purchase_quantity: quantity)).not_to be_valid, "#{quantity} が通ってしまった"
      end
    end

    it "小数3桁は、四捨五入せずにエラーにする" do
      ingredient = build(:ingredient, purchase_quantity: "0.555")
      expect(ingredient).not_to be_valid
      expect(ingredient.errors[:purchase_quantity]).to include "買った量は小数2桁までにしてください"
    end
  end

  describe "値段" do
    it "0円と 9,999,999円は登録できる" do
      expect(build(:ingredient, purchase_price: 0)).to be_valid
      expect(build(:ingredient, purchase_price: 9_999_999)).to be_valid
    end

    it "マイナス・上限を超える値・小数は登録できない" do
      [ -1, 10_000_000, 1.5 ].each do |price|
        expect(build(:ingredient, purchase_price: price)).not_to be_valid, "#{price} が通ってしまった"
      end
    end
  end

  describe "#unit_price" do
    it "値段 ÷ 量 を小数2桁で四捨五入する" do
      expect(build(:ingredient, purchase_quantity: 10, purchase_price: 250).unit_price).to eq 25
      expect(build(:ingredient, purchase_quantity: 1000, purchase_price: 230).unit_price).to eq BigDecimal("0.23")
      expect(build(:ingredient, purchase_quantity: 3, purchase_price: 100).unit_price).to eq BigDecimal("33.33")
    end
  end

  it "ユーザーを消すと、そのユーザーの食材も消える" do
    ingredient = create(:ingredient)
    ingredient.user.destroy
    expect(Ingredient.exists?(ingredient.id)).to be false
  end
end
