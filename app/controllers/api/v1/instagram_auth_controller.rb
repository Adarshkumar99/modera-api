# Instagram OAuth controller — handles Instagram account connection flow
class Api::V1::InstagramAuthController < ApplicationController
  # Skip JWT authentication for callback (Instagram calls this directly, no token)
  skip_before_action :authenticate_request, only: [:callback]

  # Generates Instagram OAuth URL and sends it to frontend
  def auth_url
    # Generate a random 16-char hex string to prevent CSRF attacks
    state = SecureRandom.hex(8)

    # Save state in DB so we can verify it when Instagram redirects back
    current_user.update!(instagram_oauth_state: state)

    # Build Instagram authorization URL with required params
    url = "https://api.instagram.com/oauth/authorize?" + {
      client_id:     ENV["INSTAGRAM_APP_ID"],       # Our Instagram App ID
      redirect_uri:  ENV["INSTAGRAM_REDIRECT_URI"], # Where Instagram will redirect after auth
      scope:         "instagram_business_basic,instagram_business_manage_comments", # Permissions we need
      response_type: "code",                        # We want an auth code (not token directly)
      state:         state                          # CSRF protection token
    }.to_query

    # Return the URL to frontend — frontend will redirect user to this URL
    render json: { url: url }
  end

  # Instagram redirects here after user approves/denies access
  def callback
    # Extract state and code from Instagram's redirect params
    state = params[:state]
    code  = params[:code]

    # Log first 10 chars of code only (security — don't log full code)
    Rails.logger.info "IG Callback — state: #{state}, code: #{code&.first(10)}"

    # Find the user who initiated this OAuth flow using the state we saved earlier
    user = User.find_by(instagram_oauth_state: state)

    # If no user found, state is invalid or tampered — abort with error
    unless user
      Rails.logger.error "IG — user not found for state: #{state}"
      return redirect_to "#{ENV['FRONTEND_URL']}/dashboard?instagram=failed&reason=state_mismatch",
        allow_other_host: true
    end

    # ── Step 1: Exchange auth code for a short-lived token (valid ~1 hour) ──
    token_res = HTTParty.post(
      "https://api.instagram.com/oauth/access_token",
      body: {
        client_id:     ENV["INSTAGRAM_APP_ID"],
        client_secret: ENV["INSTAGRAM_APP_SECRET"],
        grant_type:    "authorization_code", # We're exchanging a code, not refreshing
        redirect_uri:  ENV["INSTAGRAM_REDIRECT_URI"],
        code:          code                  # The one-time code Instagram gave us
      }
    )
    Rails.logger.info "Short-lived token response: #{token_res.parsed_response.inspect}"

    # Extract token and Instagram user ID from response
    short_token = token_res.parsed_response["access_token"]
    ig_user_id  = token_res.parsed_response["user_id"]

    # If token missing, exchange failed — redirect with error
    unless short_token
      Rails.logger.error "IG — token exchange failed: #{token_res.parsed_response.inspect}"
      return redirect_to "#{ENV['FRONTEND_URL']}/dashboard?instagram=failed&reason=token_error",
        allow_other_host: true
    end

    # ── Step 2: Exchange short-lived token for long-lived token (valid 60 days) ──
    long_token_res = HTTParty.get(
      "https://graph.instagram.com/access_token",
      query: {
        grant_type:    "ig_exchange_token",  # Special grant type for token upgrade
        client_secret: ENV["INSTAGRAM_APP_SECRET"],
        access_token:  short_token           # Pass the short token to get a long one
      }
    )
    Rails.logger.info "Long-lived token response: #{long_token_res.parsed_response.inspect}"

    long_token = long_token_res.parsed_response["access_token"]
    # Use returned expiry or default to 60 days (5184000 seconds) as fallback
    expires_in = long_token_res.parsed_response["expires_in"] || 5184000

    # If long token missing, upgrade failed — redirect with error
    unless long_token
      Rails.logger.error "IG — long token exchange failed"
      return redirect_to "#{ENV['FRONTEND_URL']}/dashboard?instagram=failed&reason=long_token_error",
        allow_other_host: true
    end

    # ── Step 3: Fetch Instagram user's profile info using the long-lived token ──
    me_res = HTTParty.get(
      "https://graph.instagram.com/v21.0/me",
      query: {
        fields:       "id,username,name", # Only fetch what we need
        access_token: long_token
      }
    )
    Rails.logger.info "IG Me: #{me_res.parsed_response.inspect}"

    username = me_res.parsed_response["username"]

    # ── Step 4: Save or update the connected Instagram account in DB ──
    # find_or_initialize_by — finds existing record or builds a new one (doesn't save yet)
    user.connected_accounts.find_or_initialize_by(provider: "instagram").tap do |acc|
      acc.provider_uid     = ig_user_id.to_s          # Instagram's user ID
      acc.access_token     = long_token                # Store long-lived token
      acc.token_expires_at = Time.current + expires_in.to_i.seconds # Calculate exact expiry time
      acc.raw_info         = {
        ig_id:    ig_user_id.to_s,
        username: username
      }
      acc.save! # Persist to DB (raises exception if validation fails)
    end

    # Clear the oauth state from DB — it's single-use, no longer needed
    user.update!(instagram_oauth_state: nil)

    Rails.logger.info "✅ Instagram connected — user: #{user.id}, ig_id: #{ig_user_id}, username: #{username}"

    # Redirect user back to frontend with success signal
    redirect_to "#{ENV['FRONTEND_URL']}/dashboard?instagram=connected",
      allow_other_host: true

  rescue => e
    # Catch any unexpected error in the entire flow
    Rails.logger.error "Instagram callback error: #{e.message}"
    Rails.logger.error e.backtrace.first(3).join("\n") # Log first 3 lines of stack trace
    # Redirect to frontend with generic failure signal
    redirect_to "#{ENV['FRONTEND_URL']}/dashboard?instagram=failed",
      allow_other_host: true
  end
end