FactoryBot.define do
  factory :recipe_ingredient do
    recipe
    ingredient { association :ingredient, user: recipe.user }
    quantity { 1 }
    sort_order { 0 }
  end
end
