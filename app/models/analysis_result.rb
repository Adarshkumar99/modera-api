class AnalysisResult < ApplicationRecord
  belongs_to :comment

  LABELS = %w[safe toxic spam hate_speech warning].freeze

  validates :label,      inclusion: { in: LABELS }
  validates :confidence, numericality: {
    greater_than_or_equal_to: 0.0,
    less_than_or_equal_to: 1.0
  }
end
