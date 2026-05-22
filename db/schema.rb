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

ActiveRecord::Schema[8.1].define(version: 2026_05_22_155911) do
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

  create_table "comments", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "external_id"
    t.string "platform", default: "manual", null: false
    t.text "raw_text", null: false
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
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

  create_table "subscriptions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "current_period_end"
    t.string "razorpay_payment_id"
    t.string "razorpay_sub_id"
    t.string "status", default: "inactive", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_subscriptions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "jti", default: "", null: false
    t.integer "monthly_usage_count", default: 0, null: false
    t.string "name", default: "", null: false
    t.string "password_digest", default: "", null: false
    t.string "plan", default: "free", null: false
    t.datetime "updated_at", null: false
    t.date "usage_reset_date"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["jti"], name: "index_users_on_jti", unique: true
    t.index ["plan"], name: "index_users_on_plan"
  end

  add_foreign_key "analysis_results", "comments"
  add_foreign_key "comments", "users"
  add_foreign_key "connected_accounts", "users"
  add_foreign_key "subscriptions", "users"
end
