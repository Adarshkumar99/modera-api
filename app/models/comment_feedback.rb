class CommentFeedback < ApplicationRecord
  belongs_to :comment
  belongs_to :user

  VALID_LABELS = %w[safe toxic spam hate_speech warning].freeze

  validates :ai_label,      inclusion: { in: VALID_LABELS }
  validates :correct_label, inclusion: { in: VALID_LABELS }
  validates :comment_text,  presence: true
  validates :comment_id,    uniqueness: { scope: :user_id, message: "already has your feedback" }

  after_create :flag_misclassified_words

  private

  STOPWORDS = %w[
    hai kya bhai yaar aur the and is are was were
    it in on at to of for a an that this ho kar
    raha rahi tha thi hum aap se ne ko mein
  ].freeze

  def flag_misclassified_words
    # Only flag when AI direction was clearly wrong
    meaningful = (
      (ai_label == "safe"   && correct_label.in?(%w[toxic hate_speech])) ||
      (ai_label.in?(%w[toxic hate_speech]) && correct_label == "safe")
    )
    return unless meaningful

    words = comment_text
      .downcase
      .gsub(/[^a-z\u0900-\u097F\s]/, " ")
      .split
      .uniq
      .reject { |w| w.length < 3 || STOPWORDS.include?(w) }

    words.each do |word|
      flagged = FlaggedWord.find_or_initialize_by(word: word)
      if flagged.new_record?
        flagged.suggested_label = correct_label
        flagged.flag_count      = 1
        flagged.save!
      else
        flagged.increment!(:flag_count)
      end
    end
  end
end
