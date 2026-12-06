json.array! @results do |result|
  json.id result.recipe.id
  json.name result.recipe.name
  json.cost_per_serving result.recipe.cost_per_serving
  json.total_ingredients result.total_ingredients
  json.missing_count result.missing_count
  json.missing result.missing_ingredients do |ingredient|
    json.ingredient_id ingredient.id
    json.name ingredient.name
  end
end
