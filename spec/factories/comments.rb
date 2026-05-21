FactoryBot.define do
  factory :comment do
    user { nil }
    platform { "MyString" }
    raw_text { "MyText" }
    status { "MyString" }
    external_id { "MyString" }
  end
end
