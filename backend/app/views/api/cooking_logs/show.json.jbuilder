json.partial! "api/cooking_logs/cooking_log", cooking_log: @cooking_log
json.note @cooking_log.note
json.purchases @cooking_log.purchases, partial: "api/purchases/purchase", as: :purchase
