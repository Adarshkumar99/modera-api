class AddPasswordResetToUsers < ActiveRecord::Migration[8.0]
  def change
    # Token stored as a hashed string (SHA256 of raw token)
    add_column :users, :reset_password_token,   :string
    # Expiry time — token invalid after 1 hour
    add_column :users, :reset_password_sent_at, :datetime

    # Index for fast lookup when user clicks reset link
    add_index :users, :reset_password_token, unique: true
  end
end
