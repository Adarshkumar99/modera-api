class Subscription < ApplicationRecord
  belongs_to :user

  STATUSES = %w[inactive active past_due cancelled].freeze

  validates :status, inclusion: { in: STATUSES }

  # Subscription active hai ya nahi
  def active?
    status == "active"
  end

  # Subscription expired hai ya nahi
  def expired?
    current_period_end.present? && current_period_end < Date.today
  end
end
