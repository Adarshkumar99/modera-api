class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string  :name,                null: false, default: ""
      t.string  :email,               null: false, default: ""
      t.string  :password_digest,     null: false, default: ""
      t.string  :plan,                null: false, default: "free"
      t.integer :monthly_usage_count, null: false, default: 0
      t.date    :usage_reset_date
      t.timestamps
    end
    add_index :users, :email, unique: true
    add_index :users, :plan
  end
end
