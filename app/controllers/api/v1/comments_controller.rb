# Handles manual comment analysis and comment history
class Api::V1::CommentsController < ApplicationController
  # POST /api/v1/comments/analyze
  # Accept comments from frontend, run AI analysis, save results
  def analyze
    # Validate input shape — must be an array, not a Hash or single value
    # (Array() on a Hash would silently produce [[k,v], ...] pairs that blow
    # up later with a confusing 500). Keep original positions/length so the
    # frontend's index-based `results[i]` mapping stays correct.
    raw = params[:comments]
    unless raw.is_a?(Array)
      return render json: { error: "comments must be an array of strings" },
                    status: :unprocessable_entity
    end

    # Take up to 50 comments, coerce each to a string (nil -> "")
    texts = raw.map(&:to_s).first(50)

    # Reject empty submissions early
    return render json: { error: "No comments provided" },
                  status: :unprocessable_entity if texts.blank?

    # Check if user has enough quota remaining for this batch
    limit_check = check_usage_limit(texts.count)

    # If quota exceeded, return limit error with plan details
    return render json: limit_check, status: :too_many_requests if limit_check[:error]

    # ── Run AI analysis OUTSIDE the DB transaction ──
    # AiClassifierService makes a network call per comment (Groq API). Doing
    # this inside ActiveRecord::Base.transaction would hold a DB connection
    # (and any locks) open for the entire duration of N slow HTTP calls,
    # risking connection-pool exhaustion under load.
    analyzed = texts.map { |text| [ text, AiClassifierService.analyze(text) ] }

    results = []

    # Now do the DB writes in a single short transaction
    ActiveRecord::Base.transaction do
      analyzed.each do |text, result|
        # Save the raw comment to DB (platform: manual = typed in, not from Instagram/YouTube)
        comment = current_user.comments.create!(
          raw_text: text,
          platform: "manual",
          status:   "completed"
        )

        # Save AI analysis result linked to this comment
        comment.analysis_results.create!(
          label:             result[:label],       # e.g. "toxic", "spam", "safe"
          confidence:        result[:confidence],  # 0.0 to 1.0
          reason:            result[:reason],      # Human-readable explanation
          detected_language: result[:language],    # e.g. "en", "hi", "ur"
          raw_response:      result                # Full AI response saved for debugging
        )

        # Build response object for this comment to send back to frontend
        results << {
          comment_id: comment.id,
          text:       text,
          label:      result[:label],
          confidence: result[:confidence],
          reason:     result[:reason],
          language:   result[:language]
        }
      end

      # Increment usage counter atomically (thread-safe DB-level increment)
      current_user.increment!(:monthly_usage_count, texts.count)
    end

    # Return all results + updated usage stats in one response
    render json: {
      results: results,
      usage:   usage_response
    }, status: :ok

  rescue => e
    # Don't leak internal exception details (SQL/gem internals) to the client
    Rails.logger.error "Comment analysis error: #{e.class} #{e.message}"
    render json: { error: "Something went wrong while analyzing comments." },
           status: :internal_server_error
  end

  # GET /api/v1/comments
  # Paginated list of all comments for current user with their analysis
  def index
    comments = current_user.comments
                            .includes(:analysis_results)  # Eager load — avoids N+1 queries
                            .order(created_at: :desc)     # Newest first
                            .page(params[:page] || 1)     # Default to page 1
                            .per(params[:per_page] || 10) # Default 10 per page

    render json: {
      comments:    ActiveModelSerializers::SerializableResource.new(comments),
      total_pages: comments.total_pages,  # For frontend pagination controls
      total_count: comments.total_count,  # Total matching records
      page:        comments.current_page  # Current active page
    }, status: :ok
  end

  # GET /api/v1/comments/:id
  # Fetch a single comment with its analysis (user can only see their own)
  def show
    # scoped to current_user — prevents accessing other users' comments
    comment = current_user.comments.find(params[:id])
    render json: CommentSerializer.new(comment), status: :ok
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Comment not found" }, status: :not_found
  end

  private

  # Check if user has enough quota for the requested batch size
  def check_usage_limit(requested_count)
    limit     = current_user.monthly_limit
    used      = current_user.monthly_usage_count
    remaining = limit - used

    # If remaining quota is less than batch size, return error hash
    if remaining < requested_count
      return {
        error:       "Monthly comment limit reached",
        plan:        current_user.plan,
        limit:       current_user.monthly_limit_display,
        used:        used,
        resets_at:   current_user.usage_reset_date, # When the monthly counter resets
        upgrade_url: "/pricing"
      }
    end

    # Return empty hash = no error = quota is fine
    {}
  end

  # Build current usage stats for the response
  def usage_response
    {
      used:      current_user.monthly_usage_count,
      limit:     current_user.monthly_limit_display,
      resets_at: current_user.usage_reset_date,
      plan:      current_user.plan
    }
  end
end
