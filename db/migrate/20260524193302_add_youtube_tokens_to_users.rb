class AddYoutubeTokensToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :youtube_access_token, :string
    add_column :users, :youtube_refresh_token, :string
    add_column :users, :youtube_token_expires_at, :datetime
    add_column :users, :youtube_channel_id, :string
    add_column :users, :youtube_channel_name, :string
  end
end
