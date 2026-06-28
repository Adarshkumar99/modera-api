require "rails_helper"

RSpec.describe Subscription, type: :model do
  let(:user) do
    User.new(
      name: "Test User",
      email: "subscriber@example.com",
      password: "long-pass-123",
      plan: "free",
      monthly_usage_count: 0
    )
  end

  it "accepts a paid plan selected by the server" do
    subscription = described_class.new(user: user, plan: "starter", status: "inactive")

    expect(subscription).to be_valid
  end

  it "rejects free or unknown subscription plans" do
    free_subscription = described_class.new(user: user, plan: "free", status: "inactive")
    unknown_subscription = described_class.new(user: user, plan: "vip", status: "inactive")

    expect(free_subscription).not_to be_valid
    expect(unknown_subscription).not_to be_valid
  end
end
