# ユーザー（データベース設計書 3.1）
class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :username, limit: 30, null: false
      t.string :password_digest, limit: 100, null: false
      t.integer :failed_login_count, null: false, default: 0
      t.datetime :locked_until

      t.timestamps
    end
    add_index :users, :username, unique: true
  end
end
