# Handles all Instagram post/comment operations for connected accounts
class Api::V1::InstagramController < ApplicationController
  # Every action requires Instagram to be connected — check karo pehle
  before_action :require_instagram!, except: [ :disconnect ]

  # Fetch posts/reels of the connected Instagram user (paginated)
  def posts
    # Get Instagram's internal user ID from our DB
    ig_id = instagram_account.provider_uid

    query = {
      fields:       "id,caption,media_type,thumbnail_url,media_url,timestamp,comments_count", # Only fetch needed fields
      access_token: instagram_token,
      limit:        24 # one page of cards — keeps each request light even for 1000+ posts
    }
    # 'after' cursor (optional) — frontend sends this back for "load more"
    query[:after] = params[:after] if params[:after].present?

    # Call Instagram Graph API to get user's media list
    response = HTTParty.get(
      "https://graph.instagram.com/v21.0/#{ig_id}/media",
      query: query
    )
    Rails.logger.info "IG Posts response: #{response.code}"

    # If no data returned, default to empty array
    data  = response.parsed_response["data"] || []

    # Shape each post into a clean hash for frontend
    posts = data.map do |p|
      {
        id:            p["id"],
        caption:       p["caption"]&.truncate(100), # Truncate long captions to 100 chars
        media_type:    p["media_type"],              # IMAGE, VIDEO, or CAROUSEL_ALBUM
        thumbnail:     p["thumbnail_url"] || p["media_url"], # Videos have thumbnail_url, images use media_url
        timestamp:     p["timestamp"],
        comment_count: p["comments_count"] || 0     # Default to 0 if no comments
      }
    end

    # next_cursor is nil when there are no more pages — frontend stops "Load more"
    next_cursor = response.parsed_response.dig("paging", "cursors", "after")
    has_more    = response.parsed_response.dig("paging", "next").present?

    render json: { posts: posts, next_cursor: has_more ? next_cursor : nil }
  rescue => e
    Rails.logger.error "Instagram posts error: #{e.message}"
    render json: { error: "Unable to fetch Instagram posts." }, status: :unprocessable_entity
  end

  # Fetch comments on a specific post (paginated)
  def comments
    media_id = params[:media_id]

    # media_id is required — return early if missing
    return render json: { error: "media_id required" }, status: :bad_request unless media_id

    query = {
      fields:       "id,text,username,timestamp,from", # 'from' is fallback for username
      access_token: instagram_token,
      limit:        50 # one page of comments — keeps each request light
    }
    # 'after' cursor (optional) — frontend sends this back for "load more"
    query[:after] = params[:after] if params[:after].present?

    # Call Instagram API to get comments for this post
    response = HTTParty.get(
      "https://graph.instagram.com/v21.0/#{media_id}/comments",
      query: query
    )
    Rails.logger.info "IG Comments response: #{response.code}"

    # Shape each comment — handle missing username gracefully
    comments = (response.parsed_response["data"] || []).map do |c|
      {
        id:        c["id"],
        text:      c["text"],
        # Try username directly, then nested 'from' object, then fallback to "Unknown"
        author:    c["username"] || c.dig("from", "username") || "Unknown",
        timestamp: c["timestamp"]
      }
    end

    next_cursor = response.parsed_response.dig("paging", "cursors", "after")
    has_more    = response.parsed_response.dig("paging", "next").present?

    render json: { comments: comments, next_cursor: has_more ? next_cursor : nil }
  rescue => e
    Rails.logger.error "Instagram comments error: #{e.message}"
    render json: { error: "Unable to fetch Instagram comments." }, status: :unprocessable_entity
  end

  # ── HIDDEN: hide_comment action (commented out — not in use currently) ──
  # Toxic comment hide karo (reversible — user can still see it)
  # def hide_comment
  #   comment_id = params[:comment_id]
  #   response = HTTParty.post(
  #     "https://graph.instagram.com/v21.0/#{comment_id}",
  #     query: {
  #       hide:         true,        # Instagram hides it from public but doesn't delete
  #       access_token: instagram_token
  #     }
  #   )
  #   Rails.logger.info "IG Hide response: #{response.parsed_response.inspect}"
  #   if response.parsed_response["success"]
  #     # Mark comment as deleted in our DB
  #     Comment.where(instagram_comment_id: comment_id, user: current_user)
  #            .update_all(auto_deleted: true)
  #     render json: { success: true }
  #   else
  #     render json: { error: response.parsed_response.inspect },
  #            status: :unprocessable_entity
  #   end
  # rescue => e
  #   Rails.logger.error "Instagram hide error: #{e.message}"
  #   render json: { error: e.message }, status: :unprocessable_entity
  # end

  # Permanently delete a toxic comment from Instagram
  def delete_comment
    comment_id = params[:comment_id]

    # Send DELETE request to Instagram API — permanent action, cannot be undone
    response = HTTParty.delete(
      "https://graph.instagram.com/v21.0/#{comment_id}",
      query: { access_token: instagram_token }
    )
    Rails.logger.info "IG Delete response status: #{response.code}"

    if response.parsed_response["success"]
      # Instagram confirmed deletion — mark it in our DB too
      # update_all skips callbacks/validations for performance (bulk update)
      Comment.where(instagram_comment_id: comment_id, user: current_user)
             .update_all(auto_deleted: true)
      render json: { success: true }
    else
      # Instagram returned failure — send error details to frontend
      render json: { error: "Instagram rejected the delete request." },
             status: :unprocessable_entity
    end
  rescue => e
    Rails.logger.error "Instagram delete error: #{e.message}"
    render json: { error: "Unable to delete the Instagram comment." }, status: :unprocessable_entity
  end

  # Disconnect the connected Instagram account — removes stored tokens/info
  def disconnect
    account = current_user.connected_accounts.find_by(provider: "instagram")
    account&.destroy!

    render json: { message: "Instagram disconnected successfully" }
  rescue => e
    Rails.logger.error "Instagram disconnect error: #{e.message}"
    render json: { error: "Unable to disconnect Instagram." }, status: :unprocessable_entity
  end

  private

  # Fetch and memoize the user's connected Instagram account from DB
  # '||=' ensures DB is hit only once per request (memoization)
  def instagram_account
    @instagram_account ||= current_user.connected_accounts.find_by(provider: "instagram")
  end

  # Extract access token from the connected account
  def instagram_token
    instagram_account.access_token
  end

  # Guard method — halt request if Instagram is not connected
  def require_instagram!
    unless instagram_account
      # NOTE: Status intentionally NOT :unauthorized (401) — frontend's global axios
      # interceptor treats any 401 as "JWT session expired" and force-logs the user out.
      # This is just "Instagram not connected yet", not an app-session issue.
      render json: { error: "Instagram not connected", code: "instagram_not_connected" },
             status: :unprocessable_entity
    end
  end
end
