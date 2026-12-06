json.partial! "api/recipes/summary", recipe: @recipe
json.instructions @recipe.instructions
json.ingredients @recipe.recipe_ingredients do |recipe_ingredient|
  json.ingredient_id recipe_ingredient.ingredient_id
  json.name recipe_ingredient.ingredient.name
  json.quantity recipe_ingredient.quantity.to_f
  json.unit recipe_ingredient.ingredient.unit
  json.cost recipe_ingredient.cost
end
