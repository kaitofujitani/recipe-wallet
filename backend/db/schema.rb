# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_06_120001) do
  create_table "cooking_logs", charset: "utf8mb4", collation: "utf8mb4_ja_0900_as_cs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "recipe_id"
    t.string "recipe_name", limit: 100, null: false
    t.date "cooked_on", null: false
    t.integer "cost", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["recipe_id"], name: "index_cooking_logs_on_recipe_id"
    t.index ["user_id", "cooked_on"], name: "index_cooking_logs_on_user_id_and_cooked_on"
    t.check_constraint "`cost` >= 0", name: "cooking_logs_cost_not_negative"
  end

  create_table "ingredients", charset: "utf8mb4", collation: "utf8mb4_ja_0900_as_cs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", limit: 50, null: false
    t.decimal "purchase_quantity", precision: 10, scale: 2, null: false
    t.string "unit", limit: 10, null: false
    t.integer "purchase_price", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "name"], name: "index_ingredients_on_user_id_and_name", unique: true
    t.check_constraint "`purchase_price` >= 0", name: "ingredients_purchase_price_non_negative"
    t.check_constraint "`purchase_quantity` > 0", name: "ingredients_purchase_quantity_positive"
  end

  create_table "purchases", charset: "utf8mb4", collation: "utf8mb4_ja_0900_as_cs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "cooking_log_id"
    t.date "purchased_on", null: false
    t.string "store", limit: 50
    t.string "item_name", limit: 100, null: false
    t.integer "amount", null: false
    t.text "memo"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cooking_log_id"], name: "index_purchases_on_cooking_log_id"
    t.index ["user_id", "purchased_on"], name: "index_purchases_on_user_id_and_purchased_on"
    t.check_constraint "`amount` >= 0", name: "purchases_amount_not_negative"
  end

  create_table "recipe_ingredients", charset: "utf8mb4", collation: "utf8mb4_ja_0900_as_cs", force: :cascade do |t|
    t.bigint "recipe_id", null: false
    t.bigint "ingredient_id", null: false
    t.decimal "quantity", precision: 10, scale: 2, null: false
    t.integer "sort_order", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ingredient_id"], name: "index_recipe_ingredients_on_ingredient_id"
    t.index ["recipe_id", "ingredient_id"], name: "index_recipe_ingredients_on_recipe_id_and_ingredient_id", unique: true
    t.check_constraint "`quantity` > 0", name: "recipe_ingredients_quantity_positive"
  end

  create_table "recipes", charset: "utf8mb4", collation: "utf8mb4_ja_0900_as_cs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", limit: 100, null: false
    t.string "category", limit: 20, null: false
    t.integer "servings", limit: 2, null: false
    t.text "instructions"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "name"], name: "index_recipes_on_user_id_and_name"
    t.check_constraint "`category` in (_utf8mb4'dish',_utf8mb4'sweets',_utf8mb4'other')", name: "recipes_category_valid"
    t.check_constraint "`servings` between 1 and 99", name: "recipes_servings_range"
  end

  create_table "sessions", charset: "utf8mb4", collation: "utf8mb4_ja_0900_as_cs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", charset: "utf8mb4", collation: "utf8mb4_ja_0900_as_cs", force: :cascade do |t|
    t.string "username", limit: 30, null: false
    t.string "password_digest", limit: 100, null: false
    t.integer "failed_login_count", default: 0, null: false
    t.datetime "locked_until"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "cooking_logs", "recipes", on_delete: :nullify
  add_foreign_key "cooking_logs", "users", on_delete: :cascade
  add_foreign_key "ingredients", "users", on_delete: :cascade
  add_foreign_key "purchases", "cooking_logs", on_delete: :nullify
  add_foreign_key "purchases", "users", on_delete: :cascade
  add_foreign_key "recipe_ingredients", "ingredients"
  add_foreign_key "recipe_ingredients", "recipes", on_delete: :cascade
  add_foreign_key "recipes", "users", on_delete: :cascade
  add_foreign_key "sessions", "users", on_delete: :cascade
end
