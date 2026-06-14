class AddInstagramFieldsToComments < ActiveRecord::Migration[8.1]
  def change
    add_column :comments, :instagram_comment_id, :string
    add_column :comments, :instagram_media_id, :string
    add_column :comments, :instagram_media_title, :string
  end
end
