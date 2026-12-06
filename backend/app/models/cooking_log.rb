# 作った記録（データベース設計書 3.5）
class CookingLog < ApplicationRecord
  MAX_PURCHASES = 20

  belongs_to :user
  # レシピを消すと空になる（データベースの外部キーで SET NULL）。記録は料理名とともに残る
  belongs_to :recipe, optional: true
  # この記録のために買ったもの。記録を消しても買い物は消えず、結びつきだけが外れる（外部キーで SET NULL）。
  # 入力のチェックは下の new_purchases_must_be_valid で行い、何行目のエラーかを返す
  has_many :purchases, -> { order(:id) }, inverse_of: :cooking_log, validate: false

  normalizes :note, with: ->(note) { note.to_s.strip.presence }

  validates :cooked_on, past_date: { label: "作った日" }
  validates :note, length: { maximum: 10_000, message: "感想は10,000文字以内で入力してください" }
  validate :recipe_must_be_chosen, on: :create
  validate :new_purchases_must_be_valid

  # 一覧で使う。この記録のために買ったものの合計を、1回の SQL で一緒に数える（記録ごとに SQL を実行しない）
  #   SELECT cooking_logs.*, COALESCE(SUM(purchases.amount), 0) AS purchased_total
  #   FROM cooking_logs LEFT OUTER JOIN purchases ON purchases.cooking_log_id = cooking_logs.id
  #   GROUP BY cooking_logs.id
  scope :with_purchased_total, lambda {
    left_joins(:purchases)
      .group(:id)
      .select("cooking_logs.*, COALESCE(SUM(purchases.amount), 0) AS purchased_total")
  }

  # 料理名と費用は、記録するときのレシピからコピーする。あとでレシピや食材の値段が変わっても、記録は変わらない
  def copy_from_recipe(recipe)
    self.recipe = recipe
    self.recipe_name = recipe&.name
    self.cost = recipe&.total_cost
  end

  # そのために買ったものを足す。rows は [{ item_name:, store:, amount:, memo: }]。
  # 買った日は作った日と同じにする（API 設計書 4.4: A-17）。保存は、この記録と同じトランザクションで行われる
  def add_purchases(rows)
    rows.each do |row|
      purchases.build(user:, purchased_on: cooked_on, **row.slice(:item_name, :store, :amount, :memo))
    end
  end

  # この記録のために買ったものの合計（F-11）
  def purchased_total
    has_attribute?(:purchased_total) ? self[:purchased_total].to_i : purchases.sum(&:amount)
  end

  private
    # レシピは、この記録の持ち主のものだけ（データベース設計書 5章）
    def recipe_must_be_chosen
      return if recipe.present? && recipe.user_id == user_id

      errors.add(:recipe_id, "レシピが見つかりません")
    end

    def new_purchases_must_be_valid
      rows = purchases.select(&:new_record?)
      errors.add(:purchases, "買ったものは#{MAX_PURCHASES}件までにしてください") if rows.size > MAX_PURCHASES

      # 行ごとのエラーは、画面がどの行かわかるよう purchases[0].amount の形で返す。
      # 買った日は作った日と同じなので、作った日のエラーとして1回だけ返す
      rows.each_with_index do |row, index|
        row.valid?
        row.errors.each do |error|
          next if error.attribute == :purchased_on

          errors.add(:"purchases[#{index}].#{error.attribute}", error.message)
        end
      end
    end
end
