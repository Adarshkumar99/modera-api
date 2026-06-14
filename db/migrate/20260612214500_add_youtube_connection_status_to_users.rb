class AddYoutubeConnectionStatusToUsers < ActiveRecord::Migration[8.1]
  def change
    # "connected" = sab theek hai
    # "needs_reconnect" = refresh token expired/revoked, user ko reconnect karna padega
    add_column :users, :youtube_connection_status, :string, default: "disconnected"
  end
end
