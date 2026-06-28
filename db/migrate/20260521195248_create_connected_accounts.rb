class CreateConnectedAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :connected_accounts do |t|
      t.references :user,             null: false, foreign_key: true
      t.string     :provider,         null: false
      t.string     :provider_uid,     null: false
      t.string     :access_token
      t.string     :refresh_token
      t.datetime   :token_expires_at
      t.jsonb      :raw_info
      t.timestamps
    end
    add_index :connected_accounts, [ :user_id, :provider ], unique: true
  end
end
