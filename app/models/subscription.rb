class Subscription < ApplicationRecord
  belongs_to :user

  STATUSES = %w[inactive active past_due cancelled].freeze

  validates :status, inclusion: { in: STATUSES }
  validates :plan, inclusion: { in: User::PLANS - [ "free" ] }, allow_nil: true

  # Subscription active hai ya nahi
  def active?
    status == "active"
  end

  # Subscription expired hai ya nahi
  def expired?
    current_period_end.present? && current_period_end < Date.today
  end
end
