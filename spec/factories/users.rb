FactoryBot.define do
  factory :user do
    name { "MyString" }
    email { "MyString" }
    password_digest { "MyString" }
    plan { "MyString" }
    monthly_usage_count { 1 }
    usage_reset_date { "2026-05-21" }
  end
end
