require "rails_helper"

RSpec.describe User, type: :model do
  def build_user(password:)
    described_class.new(
      name: "Test User",
      email: "test@example.com",
      password: password,
      plan: "free",
      monthly_usage_count: 0
    )
  end

  it "rejects passwords shorter than 10 characters" do
    user = build_user(password: "short123")

    expect(user).not_to be_valid
    expect(user.errors[:password]).to include("is too short (minimum is 10 characters)")
  end

  it "accepts passwords with at least 10 characters" do
    expect(build_user(password: "long-pass-123")).to be_valid
  end

  it "defaults new users to non-admin" do
    expect(described_class.new.admin).to be(false)
  end
end
