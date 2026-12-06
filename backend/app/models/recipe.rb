# レシピ（データベース設計書 3.3）
class Recipe < ApplicationRecord
  MAX_INGREDIENTS = 50

  belongs_to :user
  has_many :recipe_ingredients, -> { order(:sort_order) }, inverse_of: :recipe
  has_many :ingredients, through: :recipe_ingredients

  # カテゴリは文字列で保存する（dish・sweets・other）
  enum :category, { dish: "dish", sweets: "sweets", other: "other" }, validate: { message: "カテゴリを選んでください" }

  normalizes :name, with: ->(name) { name.strip }
  normalizes :instructions, with: ->(instructions) { instructions.strip.presence }

  validates :name,
            presence: { message: "料理名を入力してください" },
            length: { maximum: 100, message: "料理名は100文字以内で入力してください" }
  validates :servings,
            presence: { message: "何人分かを入力してください" },
            numericality: { only_integer: true, in: 1..99, message: "何人分かは1〜99の整数にしてください", allow_blank: true }
  validates :instructions, length: { maximum: 10_000, message: "作り方は10,000文字以内で入力してください" }
  validate :new_ingredient_rows_must_be_valid, if: -> { @new_ingredient_rows }
  after_save :save_new_ingredient_rows, if: -> { @new_ingredient_rows }

  # 料理名か材料の名前に、keyword を含むレシピ（部分一致）。照合順序が日本語向けなので、たまご で タマゴ も見つかる
  def self.search(keyword)
    pattern = "%#{sanitize_sql_like(keyword)}%"
    where(<<~SQL.squish, pattern:)
      recipes.name LIKE :pattern
      OR EXISTS (
        SELECT 1 FROM recipe_ingredients
        JOIN ingredients ON ingredients.id = recipe_ingredients.ingredient_id
        WHERE recipe_ingredients.recipe_id = recipes.id AND ingredients.name LIKE :pattern
      )
    SQL
  end

  # 材料を入れ替える。rows は [{ ingredient:, quantity: }] で、この並びが sort_order になる。
  # 保存（save）したときに、古い材料を消して入れ直す（API 設計書 4.3: A-12）
  def replace_ingredients(rows)
    @new_ingredient_rows = rows.each_with_index.map do |row, index|
      RecipeIngredient.new(recipe: self, ingredient: row[:ingredient], quantity: row[:quantity], sort_order: index)
    end
  end

  # レシピ全体の費用（四捨五入する前）。材料ごとに四捨五入すると合計がずれるので、足してから最後に1回だけ丸める
  def exact_total_cost
    recipe_ingredients.sum(BigDecimal("0"), &:exact_cost)
  end

  # レシピ全体の費用（円）
  def total_cost
    exact_total_cost.round
  end

  # 1人分の費用（円）。四捨五入する前の全体の費用を、人数で割ってから丸める
  def cost_per_serving
    (exact_total_cost / servings).round
  end

  private
    def new_ingredient_rows_must_be_valid
      rows = @new_ingredient_rows
      return errors.add(:ingredients, "材料を1つ以上入れてください") if rows.empty?

      errors.add(:ingredients, "材料は#{MAX_INGREDIENTS}件までにしてください") if rows.size > MAX_INGREDIENTS
      # 食材は、このレシピの持ち主のものだけ（データベース設計書 3.4・5章）
      if rows.any? { |row| row.ingredient.nil? || row.ingredient.user_id != user_id }
        errors.add(:ingredients, "材料に選んだ食材が見つかりません")
      end
      ingredient_ids = rows.filter_map { |row| row.ingredient&.id }
      errors.add(:ingredients, "同じ食材を2回入れることはできません") if ingredient_ids.uniq.size != ingredient_ids.size

      # 行ごとの量のエラーは、画面がどの行かわかるよう ingredients[0].quantity の形で返す
      rows.each_with_index do |row, index|
        row.valid?
        row.errors[:quantity].each { |message| errors.add(:"ingredients[#{index}].quantity", message) }
      end
    end

    # after_save は save と同じトランザクションの中で動くので、途中で失敗したらレシピの保存ごと取り消される
    def save_new_ingredient_rows
      RecipeIngredient.where(recipe_id: id).delete_all
      @new_ingredient_rows.each(&:save!)
      @new_ingredient_rows = nil
      recipe_ingredients.reset
    end
end
