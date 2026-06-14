class AddInstagramOauthStateToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :instagram_oauth_state, :string
  end
end
