FactoryBot.define do
  factory :subscription do
    user { nil }
    razorpay_sub_id { "MyString" }
    razorpay_payment_id { "MyString" }
    status { "MyString" }
    current_period_end { "2026-05-21" }
  end
end
