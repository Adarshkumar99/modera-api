# Background job — auto-moderates Instagram comments for a user
# Triggered after Instagram OAuth connection and can be scheduled periodically
class InstagramModerationJob < ApplicationJob
  queue_as :default

  def perform(user_id)
    user = User.find(user_id)
    Rails.logger.info "=== InstagramModerationJob START user_id=#{user_id} ==="

    # Find connected Instagram account for this user
    account = user.connected_accounts.find_by(provider: "instagram")

    # Skip if Instagram not connected or token is missing
    return unless account&.access_token.present?

    token = account.access_token  # OAuth access token for API calls
    ig_id = account.provider_uid  # Instagram's internal user ID

    # ── Step 1: Retry comments that failed to delete in previous run ──
    retry_pending_deletes(user, token)

    # ── Step 2: Fetch user's recent Instagram posts ──
    posts_res = HTTParty.get(
      "https://graph.instagram.com/v21.0/#{ig_id}/media",
      query: {
        fields:       "id,caption,media_type,timestamp,comments_count",
        access_token: token
      }
    )

    posts = posts_res.parsed_response["data"] || []
    Rails.logger.info "Posts found: #{posts.count}"

    # Preload all already-processed Instagram comment IDs for this user in ONE
    # query, instead of doing `Comment.exists?` per-comment inside the loop below (N+1).
    existing_comment_ids = user.comments
                               .where(platform: "instagram")
                               .pluck(:instagram_comment_id)
                               .to_set

    posts.each do |post|
      media_id    = post["id"]
      # Truncate long captions for logging/storage, fallback if no caption
      media_title = post["caption"]&.truncate(50) || "No caption"

      Rails.logger.info "Processing post: #{media_title} (#{media_id})"

      # ── Step 3: Fetch comments for this post ──
      comments_res = HTTParty.get(
        "https://graph.instagram.com/v21.0/#{media_id}/comments",
        query: {
          fields:       "id,text,username,timestamp,from", # 'from' is fallback for username
          access_token: token
        }
      )

      comments = comments_res.parsed_response["data"] || []
      Rails.logger.info "Comments found: #{comments.count}"

      comments.each do |c|
        comment_id = c["id"]
        text       = c["text"]
        # Try direct username first, then nested 'from' object, then fallback
        author     = c["username"] || c.dig("from", "username") || "Unknown"

        Rails.logger.info "Comment: '#{text&.first(50)}' by #{author}"

        # ── Step 4: Skip if already analyzed in a previous run ──
        if existing_comment_ids.include?(comment_id)
          Rails.logger.info "Already analyzed — skipping #{comment_id}"
          next
        end

        # ── Step 5: Save raw comment to DB with 'processing' status ──
        comment = Comment.create!(
          user:                  user,
          platform:              "instagram",
          raw_text:              text,
          instagram_comment_id:  comment_id,
          instagram_media_id:    media_id,
          instagram_media_title: media_title,
          author_name:           author,
          status:                "processing" # Will update after AI analysis
        )

        # ── Step 6: Run AI toxicity analysis on comment text ──
        result = AiClassifierService.analyze(text)
        Rails.logger.info "AI result: #{result[:label]} (#{result[:confidence]})"

        # Save analysis result linked to this comment
        AnalysisResult.create!(
          comment:           comment,
          label:             result[:label],      # e.g. "toxic", "safe", "spam"
          confidence:        result[:confidence], # 0.0 to 1.0
          detected_language: result[:language],   # e.g. "en", "hi", "ur"
          reason:            result[:reason]      # Human-readable explanation
        )

        # Mark comment as fully analyzed
        comment.update!(status: "completed")

        # Track this comment as seen so duplicate API pages don't reprocess it
        existing_comment_ids << comment_id

        # ── Step 7: Auto-delete if toxic or hate speech ──
        if result[:label].in?([ "toxic", "hate_speech" ])
          begin
            delete_res = HTTParty.delete(
              "https://graph.instagram.com/v21.0/#{comment_id}",
              query: { access_token: token }
            )

            if delete_res.parsed_response["success"]
              # Instagram confirmed deletion
              comment.update!(auto_deleted: true, status: "completed")
            else
              # Instagram returned failure — mark for retry next run
              comment.update!(status: "delete_pending")
            end
          rescue => e
            # Network or unexpected error — mark for retry next run
            Rails.logger.error "❌ Delete failed: #{e.message}"
            comment.update!(status: "delete_pending")
          end
        end
      end
    end
  end

  private

  # Retry deleting Instagram comments that failed in a previous job run
  def retry_pending_deletes(user, token)
    pending = Comment.where(user: user, platform: "instagram", status: "delete_pending")

    # Nothing to retry — exit early
    return if pending.empty?

    Rails.logger.info "Retrying #{pending.count} pending Instagram deletes..."

    pending.each do |comment|
      begin
        res = HTTParty.delete(
          "https://graph.instagram.com/v21.0/#{comment.instagram_comment_id}",
          query: { access_token: token }
        )

        if res.parsed_response["success"]
          # Successfully deleted this time
          comment.update!(auto_deleted: true, status: "completed")
          Rails.logger.info "✅ Retry success: #{comment.instagram_comment_id}"
        elsif res.code == 404
          # Comment already deleted externally — treat as done
          comment.update!(auto_deleted: true, status: "completed")
          Rails.logger.info "Already gone: #{comment.instagram_comment_id}"
        else
          # Instagram returned another error — leave as delete_pending for next retry
          Rails.logger.error "❌ Retry failed: #{res.parsed_response.inspect}"
        end

      rescue => e
        # Network or unexpected error — leave as delete_pending for next retry
        Rails.logger.error "❌ Retry error: #{e.message}"
      end
    end
  end
end
