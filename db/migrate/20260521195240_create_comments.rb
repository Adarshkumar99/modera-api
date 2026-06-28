class CreateComments < ActiveRecord::Migration[8.1]
  def change
    create_table :comments do |t|
      t.references :user,      null: false, foreign_key: true
      t.string     :platform,  null: false, default: "manual"
      t.text       :raw_text,  null: false
      t.string     :status,    null: false, default: "pending"
      t.string     :external_id
      t.timestamps
    end
    add_index :comments, [ :user_id, :created_at ]
    add_index :comments, :status
  end
end
