class AddYoutubeStateToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :youtube_oauth_state, :string
  end
end
