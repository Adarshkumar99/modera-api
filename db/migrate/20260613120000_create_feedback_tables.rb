class CreateFeedbackTables < ActiveRecord::Migration[8.1]
  def change
    create_table :comment_feedbacks do |t|
      t.references :comment,       null: false, foreign_key: true
      t.references :user,          null: false, foreign_key: true
      t.string     :ai_label,      null: false
      t.string     :correct_label, null: false
      t.text       :comment_text,  null: false
      t.timestamps
    end

    add_index :comment_feedbacks, [ :comment_id, :user_id ], unique: true
    add_index :comment_feedbacks, :correct_label

    create_table :flagged_words do |t|
      t.string  :word,            null: false
      t.string  :suggested_label, null: false
      t.integer :flag_count,      null: false, default: 1
      t.string  :status,          null: false, default: "pending"
      t.timestamps
    end

    add_index :flagged_words, :word,   unique: true
    add_index :flagged_words, :status
  end
end
