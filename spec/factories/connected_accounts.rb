FactoryBot.define do
  factory :connected_account do
    user { nil }
    provider { "MyString" }
    provider_uid { "MyString" }
    access_token { "MyString" }
    refresh_token { "MyString" }
    token_expires_at { "2026-05-21 21:41:27" }
    raw_info { "" }
  end
end
