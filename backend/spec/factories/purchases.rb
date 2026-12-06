FactoryBot.define do
  factory :purchase do
    user
    purchased_on { Date.current }
    sequence(:item_name) { |n| "買ったもの#{n}" }
    amount { 500 }
  end
end
