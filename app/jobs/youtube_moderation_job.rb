# Background job — auto-moderates YouTube comments for a user
# Triggered after YouTube OAuth connection and can be scheduled periodically
class YoutubeModerationJob < ApplicationJob
  queue_as :default

  def perform(user_id)
    user = User.find(user_id)

    # Skip if user has disconnected YouTube or token is missing
    return unless user.youtube_access_token.present?

    # Build authenticated YouTube API service for this user
    service = build_youtube_service(user)

    begin
      # ── Step 1: Retry any comments that failed to delete in previous run ──
      retry_pending_deletes(user, service)

      # ── Step 2: Fetch user's YouTube channel upload playlist ──
      # 'contentDetails' contains the uploads playlist ID
      channel_res      = service.list_channels("contentDetails", mine: true)
      uploads_playlist = channel_res.items.first
                           &.content_details&.related_playlists&.uploads
    rescue Google::Apis::AuthorizationError, Signet::AuthorizationError => e
      # refresh_token expired/revoked — user ko reconnect karna padega
      return mark_needs_reconnect(user)
    end

    # If channel has no uploads playlist, nothing to moderate
    return unless uploads_playlist

    # Fetch latest 20 videos from the uploads playlist
    playlist_res = service.list_playlist_items(
      "snippet,contentDetails", # snippet = title, contentDetails = video_id
      playlist_id: uploads_playlist,
      max_results: 20
    )

    # Preload all already-processed YouTube comment IDs for this user in ONE query,
    # instead of doing `Comment.exists?` per-comment inside the loop below (N+1).
    existing_comment_ids = user.comments
                               .where(platform: "youtube")
                               .pluck(:youtube_comment_id)
                               .to_set

    # Process each video one by one
    playlist_res.items.each do |item|
      video_id    = item.content_details.video_id
      video_title = item.snippet.title

      # Fetch top-level comments for this video (max 100)
      begin
        comments_res = service.list_comment_threads(
          "snippet",
          video_id:    video_id,
          max_results: 100,
          text_format: "plainText" # Get plain text, not HTML-encoded
        )
      rescue => e
        # Some videos have comments disabled — skip and continue to next video
        next
      end

      # Process each comment thread (top-level comment only, not replies)
      comments_res.items.each do |thread|
        snippet    = thread.snippet.top_level_comment.snippet
        comment_id = thread.id
        text       = snippet.text_display
        author     = snippet.author_display_name

        Rails.logger.info "Comment: '#{text[0..50]}' by #{author}"

        # ── Step 3: Skip if already analyzed in a previous run ──
        if existing_comment_ids.include?(comment_id)
          next
        end

        # ── Step 4: Save raw comment to DB with 'processing' status ──
        comment = Comment.create!(
          user:                user,
          platform:            "youtube",
          raw_text:            text,
          youtube_comment_id:  comment_id,
          youtube_video_id:    video_id,
          youtube_video_title: video_title,
          author_name:         author,
          status:              "processing" # Will be updated after AI analysis
        )

        # ── Step 5: Run AI toxicity analysis on comment text ──
        result = AiClassifierService.analyze(text)
        Rails.logger.info "AI result: #{result[:label]} (#{result[:confidence]})"

        # Save analysis result linked to this comment
        AnalysisResult.create!(
          comment:           comment,
          label:             result[:label],       # e.g. "toxic", "safe", "spam"
          confidence:        result[:confidence],  # 0.0 to 1.0
          detected_language: result[:language],    # e.g. "en", "hi"
          reason:            result[:reason]       # Human-readable explanation
        )

        # Mark comment as fully analyzed
        comment.update!(status: "completed")

        # Track this comment as seen so we don't re-process it again within
        # the same run if it appears twice (e.g. duplicate API pages)
        existing_comment_ids << comment_id

        # ── Step 6: Auto-delete if toxic or hate speech ──
        if result[:label].in?([ "toxic", "hate_speech" ])
          Rails.logger.info "TOXIC detected — attempting delete #{comment_id}"
          begin
            service.delete_comment(comment_id)
            comment.update!(auto_deleted: true)
            Rails.logger.info "✅ Auto-deleted: #{comment_id}"
          rescue => e
            Rails.logger.error "❌ Delete failed: #{e.class} — #{e.message}"
            # Mark for retry — next job run will attempt delete again
            comment.update!(status: "delete_pending")
          end
        end
      end
    end
  end

  private

  # Handle expired/revoked refresh token — mark user for reconnect
  def mark_needs_reconnect(user)
    user.update!(
      youtube_connection_status: "needs_reconnect",
      youtube_access_token:      nil,
      youtube_refresh_token:     nil,
      youtube_token_expires_at:  nil
    )
    Rails.logger.error "⚠️ YouTube token expired/revoked for user #{user.id} — marked needs_reconnect"
  end

  # Retry deleting comments that failed in a previous job run
  def retry_pending_deletes(user, service)
    pending = Comment.where(user: user, status: "delete_pending")

    # Nothing to retry — exit early
    return if pending.empty?

    Rails.logger.info "Retrying #{pending.count} pending deletes..."

    pending.each do |comment|
      begin
        service.delete_comment(comment.youtube_comment_id)
        comment.update!(auto_deleted: true, status: "completed")
        Rails.logger.info "✅ Retry success: #{comment.youtube_comment_id}"

      rescue Google::Apis::ClientError => e
        # Comment already deleted externally or account lost permission
        if e.message.include?("notFound") || e.message.include?("forbidden")
          # Treat as deleted — no point retrying again
          comment.update!(status: "completed", auto_deleted: true)
          Rails.logger.info "Already gone: #{comment.youtube_comment_id}"
        else
          Rails.logger.error "❌ Retry failed: #{e.message}"
        end

      rescue => e
        # Unknown error — leave as delete_pending for next retry
        Rails.logger.error "❌ Retry error: #{e.message}"
      end
    end
  end

  # Build an authenticated YouTube API service instance for the given user
  def build_youtube_service(user)
    service = Google::Apis::YoutubeV3::YouTubeService.new

    # Attach OAuth credentials — auto-refreshes token if expired
    service.authorization = Google::Auth::UserRefreshCredentials.new(
      client_id:     ENV["GOOGLE_CLIENT_ID"],
      client_secret: ENV["GOOGLE_CLIENT_SECRET"],
      access_token:  user.youtube_access_token,  # Short-lived token
      refresh_token: user.youtube_refresh_token  # Used to get new access_token
    )

    service
  end
end
