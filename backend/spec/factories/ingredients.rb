FactoryBot.define do
  factory :ingredient do
    user
    sequence(:name) { |n| "食材#{n}" }
    purchase_quantity { 10 }
    unit { "個" }
    purchase_price { 250 }
  end
end
