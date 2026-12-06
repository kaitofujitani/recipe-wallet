FactoryBot.define do
  factory :recipe do
    user
    sequence(:name) { |n| "レシピ#{n}" }
    category { "dish" }
    servings { 2 }

    # 材料を入れるときは ingredient_rows: [{ ingredient:, quantity: }] を渡す
    transient do
      ingredient_rows { [] }
    end

    after(:build) do |recipe, evaluator|
      recipe.replace_ingredients(evaluator.ingredient_rows) if evaluator.ingredient_rows.any?
    end
  end
end
