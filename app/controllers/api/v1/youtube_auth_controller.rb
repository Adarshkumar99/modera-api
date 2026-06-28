# Handles YouTube OAuth connection flow via OmniAuth
class Api::V1::YoutubeAuthController < ApplicationController
  # These actions are called by Google/OmniAuth — no JWT token available here
  skip_before_action :authenticate_request, only: [ :callback, :failure ]

  # ── OLD APPROACH (commented out) ──
  # Session-based callback — abandoned because session wasn't reliable
  # across redirects in this setup. Replaced with state param approach below.
  # def callback
  #   auth  = request.env["omniauth.auth"]
  #   token = session[:user_token]  # ← session se lo (purana tarika)
  #   ...
  # end

  # Generate YouTube OAuth URL and send to frontend
  def auth_url
    # Generate a random 32-char hex string for CSRF protection
    state = SecureRandom.hex(16)

    # Save state in DB to verify when Google redirects back
    current_user.update!(youtube_oauth_state: state)

    # Build OmniAuth URL with state as a query param (session not used here)
    # OmniAuth will forward this param back to us in the callback
    url = "#{request.base_url}/auth/youtube?user_token=#{state}"

    render json: { url: url }
  end

  # Google redirects here after user approves/denies YouTube access
  def callback
    # OmniAuth populates this after successful Google auth
    auth = request.env["omniauth.auth"]

    # Retrieve the state param we sent in auth_url (passed back by OmniAuth)
    token = request.env["omniauth.params"]&.dig("user_token")

    # Find the user who initiated this OAuth flow using the saved state
    user = User.find_by(youtube_oauth_state: token)

    # If no user found, state is missing or tampered — abort
    if user.nil?
      redirect_to "#{ENV['FRONTEND_URL']}/dashboard?youtube=failed&reason=no_user",
        allow_other_host: true
      return
    end

    # Save all YouTube credentials and channel info to DB
    user.update!(
      youtube_access_token:     auth.credentials.token,          # Short-lived access token
      youtube_refresh_token:    auth.credentials.refresh_token,  # Long-lived refresh token
      youtube_token_expires_at: Time.at(auth.credentials.expires_at), # Convert Unix timestamp to Time
      youtube_channel_id:       auth.extra.raw_info.sub,         # Google's unique user ID
      youtube_channel_name:     auth.info.name,                  # Channel display name
      youtube_oauth_state:      nil                              # Clear state — single use only
    )

    # Kick off background job to start auto-moderating YouTube comments
    YoutubeModerationJob.perform_later(user.id)

    # Redirect to frontend with success signal
    redirect_to "#{ENV['FRONTEND_URL']}/dashboard?youtube=connected",
      allow_other_host: true

  rescue => e
    Rails.logger.error "YOUTUBE ERROR: #{e.message}"
    redirect_to "#{ENV['FRONTEND_URL']}/dashboard?youtube=failed",
      allow_other_host: true
    # NOTE: 'endo' below is a typo/dead code — this line never executes
    # endo "#{ENV['FRONTEND_URL']}/dashboard?youtube=failed", allow_other_host: true
  end

  # OmniAuth calls this automatically if user denies access or any OAuth error occurs
  def failure
    redirect_to "#{ENV['FRONTEND_URL']}/dashboard?youtube=failed",
      allow_other_host: true
  end
end
