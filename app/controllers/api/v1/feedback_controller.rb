class Api::V1::FeedbackController < ApplicationController
  before_action :require_admin!, only: [ :flagged_words, :approve_word, :reject_word ]

  # POST /api/v1/comments/:comment_id/feedback
  def create
    comment = current_user.comments.find(params[:comment_id])

    ai_label = comment.analysis_results.order(:created_at).last&.label || "unknown"

    correct_label = params[:correct_label].to_s.strip
    unless CommentFeedback::VALID_LABELS.include?(correct_label)
      return render json: { error: "Invalid label. Must be one of: #{CommentFeedback::VALID_LABELS.join(', ')}" },
                    status: :unprocessable_entity
    end

    if ai_label == correct_label
      return render json: { message: "No correction needed — AI label matches your selection." }, status: :ok
    end

    feedback = CommentFeedback.find_or_initialize_by(comment: comment, user: current_user)
    feedback.assign_attributes(
      ai_label:      ai_label,
      correct_label: correct_label,
      comment_text:  comment.raw_text
    )

    if feedback.save
      render json: {
        message:            "Feedback saved.",
        ai_label:           ai_label,
        correct_label:      correct_label,
        review_ready_count: FlaggedWord.review_ready.count
      }, status: :created
    else
      render json: { errors: feedback.errors.full_messages }, status: :unprocessable_entity
    end

  rescue ActiveRecord::RecordNotFound
    render json: { error: "Comment not found" }, status: :not_found
  rescue => e
    Rails.logger.error "Feedback create error: #{e.message}"
    render json: { error: "Something went wrong." }, status: :internal_server_error
  end

  # GET /api/v1/feedback/flagged_words
  def flagged_words
    words = FlaggedWord.review_ready.limit(50)

    render json: {
      flagged_words: words.map { |w|
        {
          id:              w.id,
          word:            w.word,
          suggested_label: w.suggested_label,
          flag_count:      w.flag_count,
          status:          w.status
        }
      },
      total: words.size
    }
  rescue => e
    Rails.logger.error "Flagged words error: #{e.message}"
    render json: { error: "Something went wrong." }, status: :internal_server_error
  end

  # PATCH /api/v1/feedback/flagged_words/:id/approve
  def approve_word
    word = FlaggedWord.find(params[:id])
    word.update!(status: "approved")
    render json: { message: "\"#{word.word}\" approved as #{word.suggested_label}." }
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Word not found" }, status: :not_found
  end

  # PATCH /api/v1/feedback/flagged_words/:id/reject
  def reject_word
    word = FlaggedWord.find(params[:id])
    word.update!(status: "rejected")
    render json: { message: "\"#{word.word}\" dismissed." }
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Word not found" }, status: :not_found
  end

  private

  def require_admin!
    return if current_user.admin?

    render json: { error: "Admin access required." }, status: :forbidden
  end
end
