class AddYoutubeFieldsToComments < ActiveRecord::Migration[8.1]
  def change
    add_column :comments, :youtube_comment_id, :string
    add_column :comments, :youtube_video_id, :string
    add_column :comments, :youtube_video_title, :string
    add_column :comments, :author_name, :string
    add_column :comments, :auto_deleted, :boolean
  end
end
