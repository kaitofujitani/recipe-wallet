FactoryBot.define do
  factory :cooking_log do
    user
    recipe { association :recipe, user: }
    recipe_name { recipe&.name || "消したレシピ" }
    cooked_on { Date.current }
    cost { 180 }
  end
end
