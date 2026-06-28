# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_06_18_000001) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "analysis_results", force: :cascade do |t|
    t.bigint "comment_id", null: false
    t.decimal "confidence", precision: 5, scale: 4, null: false
    t.datetime "created_at", null: false
    t.string "detected_language"
    t.string "label", null: false
    t.jsonb "raw_response"
    t.text "reason"
    t.datetime "updated_at", null: false
    t.index ["comment_id"], name: "index_analysis_results_on_comment_id"
    t.index ["label"], name: "index_analysis_results_on_label"
  end

  create_table "comment_feedbacks", force: :cascade do |t|
    t.string "ai_label", null: false
    t.bigint "comment_id", null: false
    t.text "comment_text", null: false
    t.string "correct_label", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["comment_id", "user_id"], name: "index_comment_feedbacks_on_comment_id_and_user_id", unique: true
    t.index ["comment_id"], name: "index_comment_feedbacks_on_comment_id"
    t.index ["correct_label"], name: "index_comment_feedbacks_on_correct_label"
    t.index ["user_id"], name: "index_comment_feedbacks_on_user_id"
  end

  create_table "comments", force: :cascade do |t|
    t.string "author_name"
    t.boolean "auto_deleted"
    t.datetime "created_at", null: false
    t.string "external_id"
    t.string "instagram_comment_id"
    t.string "instagram_media_id"
    t.string "instagram_media_title"
    t.string "platform", default: "manual", null: false
    t.text "raw_text", null: false
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "youtube_comment_id"
    t.string "youtube_video_id"
    t.string "youtube_video_title"
    t.index ["status"], name: "index_comments_on_status"
    t.index ["user_id", "created_at"], name: "index_comments_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "connected_accounts", force: :cascade do |t|
    t.string "access_token"
    t.datetime "created_at", null: false
    t.string "provider", null: false
    t.string "provider_uid", null: false
    t.jsonb "raw_info"
    t.string "refresh_token"
    t.datetime "token_expires_at"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id", "provider"], name: "index_connected_accounts_on_user_id_and_provider", unique: true
    t.index ["user_id"], name: "index_connected_accounts_on_user_id"
  end

  create_table "flagged_words", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "flag_count", default: 1, null: false
    t.string "status", default: "pending", null: false
    t.string "suggested_label", null: false
    t.datetime "updated_at", null: false
    t.string "word", null: false
    t.index ["status"], name: "index_flagged_words_on_status"
    t.index ["word"], name: "index_flagged_words_on_word", unique: true
  end

  create_table "subscriptions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "current_period_end"
    t.string "plan"
    t.string "razorpay_payment_id"
    t.string "razorpay_sub_id"
    t.string "status", default: "inactive", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_subscriptions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "instagram_oauth_state"
    t.string "jti", default: "", null: false
    t.integer "monthly_usage_count", default: 0, null: false
    t.string "name", default: "", null: false
    t.string "password_digest", default: "", null: false
    t.string "plan", default: "free", null: false
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.string "telegram_chat_id"
    t.datetime "updated_at", null: false
    t.date "usage_reset_date"
    t.string "youtube_access_token"
    t.string "youtube_channel_id"
    t.string "youtube_channel_name"
    t.string "youtube_connection_status", default: "disconnected"
    t.string "youtube_oauth_state"
    t.string "youtube_refresh_token"
    t.datetime "youtube_token_expires_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["jti"], name: "index_users_on_jti", unique: true
    t.index ["plan"], name: "index_users_on_plan"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "analysis_results", "comments"
  add_foreign_key "comment_feedbacks", "comments"
  add_foreign_key "comment_feedbacks", "users"
  add_foreign_key "comments", "users"
  add_foreign_key "connected_accounts", "users"
  add_foreign_key "subscriptions", "users"
end
