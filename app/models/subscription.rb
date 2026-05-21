class Subscription < ApplicationRecord
  belongs_to :user

  STATUSES = %w[inactive active past_due cancelled].freeze

  validates :status, inclusion: { in: STATUSES }
end