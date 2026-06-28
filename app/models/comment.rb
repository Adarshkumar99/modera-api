class Comment < ApplicationRecord
  belongs_to :user
  has_many   :analysis_results, dependent: :destroy

  PLATFORMS = %w[manual youtube instagram telegram].freeze
  STATUSES  = %w[pending processing completed failed].freeze

  validates :raw_text,  presence: true
  validates :platform,  inclusion: { in: PLATFORMS }
  validates :status,    inclusion: { in: STATUSES }
end
