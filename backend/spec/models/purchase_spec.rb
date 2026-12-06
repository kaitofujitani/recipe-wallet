require "rails_helper"

RSpec.describe Purchase, type: :model do
  around { |example| travel_to(Time.zone.local(2026, 12, 6, 12, 0)) { example.run } }

  it "正しい値なら保存できる。品名・お店・メモの前後の空白は取り除く" do
    purchase = create(:purchase, item_name: " 鶏もも肉 ", store: "  ", memo: " 特売 ")

    expect(purchase.reload).to have_attributes(item_name: "鶏もも肉", store: nil, memo: "特売")
  end

  it "金額は 0〜9,999,999 の整数" do
    expect(build(:purchase, amount: 0)).to be_valid
    expect(build(:purchase, amount: 9_999_999)).to be_valid
    [ -1, 10_000_000, 1.5, nil ].each do |amount|
      expect(build(:purchase, amount:)).not_to be_valid, "#{amount.inspect} が通ってしまった"
    end
  end

  it "品名は 1〜100 文字、お店は 50 文字まで" do
    expect(build(:purchase, item_name: "あ" * 100, store: "あ" * 50)).to be_valid
    expect(build(:purchase, item_name: "")).not_to be_valid
    expect(build(:purchase, item_name: "あ" * 101)).not_to be_valid
    expect(build(:purchase, store: "あ" * 51)).not_to be_valid
  end

  it "買った日に未来の日付は入れられない" do
    purchase = build(:purchase, purchased_on: "2026-12-07")

    expect(purchase).not_to be_valid
    expect(purchase.errors[:purchased_on]).to eq [ "買った日に未来の日付は入れられません" ]
  end

  it "ほかのユーザーの作った記録とは結びつけられない（データベース設計書 5章）" do
    purchase = build(:purchase, cooking_log: create(:cooking_log))

    expect(purchase).not_to be_valid
    expect(purchase.errors[:cooking_log_id]).to eq [ "作った記録が見つかりません" ]
  end

  it "金額が負の数なら、データベースの CHECK 制約でも止まる" do
    purchase = create(:purchase)

    expect { purchase.update_column(:amount, -1) }.to raise_error(ActiveRecord::StatementInvalid)
  end
end
