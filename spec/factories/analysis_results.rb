FactoryBot.define do
  factory :analysis_result do
    comment { nil }
    label { "MyString" }
    confidence { "9.99" }
    detected_language { "MyString" }
    reason { "MyText" }
    raw_response { "" }
  end
end
