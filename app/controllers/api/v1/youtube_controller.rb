# Handles all YouTube video/comment operations for connected accounts
class Api::V1::YoutubeController < ApplicationController
  # Refresh token expired/revoked — user ko frontend par "Reconnect YouTube" dikhana hoga
  rescue_from Signet::AuthorizationError, with: :handle_youtube_auth_error
  rescue_from Google::Apis::AuthorizationError, with: :handle_youtube_auth_error

  # Fetch uploaded videos of the connected YouTube channel (paginated)
  def videos
    # Initialize YouTube API service
    service = Google::Apis::YoutubeV3::YouTubeService.new
    # Attach OAuth credentials to every API call
    service.authorization = access_token

    # Step 1: Get the channel's upload playlist ID
    # 'contentDetails' field contains related playlists (uploads, likes, etc.)
    channel_res = service.list_channels("contentDetails", mine: true)

    # Dig into response to get the uploads playlist ID
    uploads_playlist = channel_res.items.first
      &.content_details&.related_playlists&.uploads

    # If no uploads playlist found, return empty list
    return render json: { videos: [], next_page_token: nil } unless uploads_playlist

    # Step 2: Fetch one page of videos from the uploads playlist
    # page_token (optional) — frontend sends this back for "load more"
    playlist_res = service.list_playlist_items(
      "snippet,contentDetails", # snippet = title/thumbnail, contentDetails = video_id
      playlist_id: uploads_playlist,
      max_results: 24,                 # ~1 row of cards per page — keeps each request light
      page_token:  params[:page_token].presence
    )

    # Shape each playlist item into a clean hash for frontend
    videos = playlist_res.items.map do |item|
      vid_id = item.content_details.video_id
      {
        id:            vid_id,
        title:         item.snippet.title,
        thumbnail:     item.snippet.thumbnails&.medium&.url, # nil-safe — some videos may lack thumbnails
        published_at:  item.snippet.published_at,
        comment_count: 0 # Placeholder — not fetched here for performance
      }
    end

    # next_page_token is nil when there are no more pages — frontend stops "Load more"
    render json: { videos: videos, next_page_token: playlist_res.next_page_token }
  rescue Signet::AuthorizationError, Google::Apis::AuthorizationError => e
    handle_youtube_auth_error(e)
  rescue => e
    Rails.logger.error "YouTube videos error: #{e.message}"
    render json: { error: "Unable to fetch YouTube videos." }, status: :unprocessable_entity
  end

  # Fetch top-level comments for a specific video (paginated)
  def comments
    service = Google::Apis::YoutubeV3::YouTubeService.new
    service.authorization = access_token

    # Fetch comment threads (top-level comments with reply counts)
    res = service.list_comment_threads(
      "snippet",                    # Only fetch snippet (we don't need replies here)
      video_id:    params[:video_id],
      max_results: 100,             # Max allowed per page by YouTube API
      page_token:  params[:page_token].presence, # optional — frontend sends back for "load more"
      text_format: "plainText"      # Return plain text, not HTML-encoded text
    )

    # Shape each comment thread into a clean hash
    comments = res.items.map do |item|
      snippet = item.snippet.top_level_comment.snippet # Dig into nested snippet
      {
        id:     item.id,
        text:   snippet.text_display,
        author: snippet.author_display_name,
        likes:  snippet.like_count,
        date:   snippet.published_at
      }
    end

    render json: { comments: comments, next_page_token: res.next_page_token }
  rescue Signet::AuthorizationError, Google::Apis::AuthorizationError => e
    handle_youtube_auth_error(e)
  rescue => e
    Rails.logger.error "YouTube comments error: #{e.message}"
    render json: { error: "Unable to fetch YouTube comments." }, status: :unprocessable_entity
  end

  # Permanently delete a comment by its ID
  def delete_comment
    service = Google::Apis::YoutubeV3::YouTubeService.new
    service.authorization = access_token

    # YouTube API delete — no response body on success (returns nil)
    service.delete_comment(params[:comment_id])

    render json: { message: "Comment deleted successfully" }
  rescue Signet::AuthorizationError, Google::Apis::AuthorizationError => e
    handle_youtube_auth_error(e)
  rescue => e
    Rails.logger.error "YouTube comment deletion error: #{e.message}"
    render json: { error: "Unable to delete the YouTube comment." }, status: :unprocessable_entity
    # NOTE: Second render below is dead code — only first render executes
    # render json: { error: e.message }, status: :unprocessable_entity
  end

  # Disconnect the connected YouTube channel — clears all stored tokens/info
  def disconnect
    current_user.update!(
      youtube_connection_status: "disconnected",
      youtube_access_token:      nil,
      youtube_refresh_token:     nil,
      youtube_token_expires_at:  nil,
      youtube_channel_id:        nil,
      youtube_channel_name:      nil
    )

    render json: { message: "YouTube disconnected successfully" }
  rescue => e
    Rails.logger.error "YouTube disconnect error: #{e.message}"
    render json: { error: "Unable to disconnect YouTube." }, status: :unprocessable_entity
  end

  private

  # Refresh token expired/revoked — mark user as needing reconnect and tell frontend
  def handle_youtube_auth_error(e)
    Rails.logger.error "YouTube auth error for user #{current_user.id}: #{e.message}"

    current_user.update!(
      youtube_connection_status: "needs_reconnect",
      youtube_access_token:      nil,
      youtube_refresh_token:     nil,
      youtube_token_expires_at:  nil
    )

    # NOTE: Status intentionally NOT :unauthorized (401) — frontend's global axios
    # interceptor treats any 401 as "JWT session expired" and force-logs the user out.
    # This is a YouTube-specific reconnect issue, not an app-session issue.
    render json: {
      error: "YouTube connection expired. Please reconnect your account.",
      code:  "youtube_reconnect_required"
    }, status: :unprocessable_entity
  end

  # Build and return OAuth credentials for YouTube API calls
  def access_token
    # Agar token already clear ho gaya hai (needs_reconnect), seedha error do
    if current_user.youtube_access_token.blank? || current_user.youtube_refresh_token.blank?
      raise Signet::AuthorizationError, "YouTube not connected"
    end

    # If token is expired, refresh it before building credentials
    if current_user.youtube_token_expires_at.nil? || current_user.youtube_token_expires_at < Time.now
      refresh_access_token # Updates DB with new token and expiry
    end

    # Build credentials object using current (possibly just-refreshed) token
    Google::Auth::UserRefreshCredentials.new(
      client_id:     ENV["GOOGLE_CLIENT_ID"],
      client_secret: ENV["GOOGLE_CLIENT_SECRET"],
      access_token:  current_user.youtube_access_token,  # Short-lived token
      refresh_token: current_user.youtube_refresh_token  # Long-lived token for refreshing
    )
  end

  # Use refresh_token to get a new access_token from Google and save to DB
  def refresh_access_token
    credentials = Google::Auth::UserRefreshCredentials.new(
      client_id:     ENV["GOOGLE_CLIENT_ID"],
      client_secret: ENV["GOOGLE_CLIENT_SECRET"],
      refresh_token: current_user.youtube_refresh_token  # No access_token needed here
    )

    # Makes HTTP call to Google to get a fresh access_token
    credentials.refresh!

    # Persist new token and recalculated expiry time to DB
    current_user.update!(
      youtube_access_token:     credentials.access_token,
      youtube_token_expires_at: Time.now + credentials.expires_in.to_i.seconds
    )
  end
end
