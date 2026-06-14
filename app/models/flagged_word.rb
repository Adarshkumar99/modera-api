class FlaggedWord < ApplicationRecord
  VALID_LABELS   = %w[toxic hate_speech spam safe].freeze
  VALID_STATUSES = %w[pending approved rejected].freeze

  validates :word,            presence: true, uniqueness: true
  validates :suggested_label, inclusion: { in: VALID_LABELS }
  validates :status,          inclusion: { in: VALID_STATUSES }

  scope :review_ready, -> { where(status: "pending").where("flag_count >= ?", 3).order(flag_count: :desc) }
  scope :approved,     -> { where(status: "approved") }
  scope :pending,      -> { where(status: "pending") }
end
