# UserMailer — handles all transactional emails for ModeraAI
# Emails: welcome (on signup), forgot_password (reset link)
class UserMailer < ApplicationMailer
  default from: "ModeraAI <noreply@moderaai.com>"

  FRONTEND_URL = ENV.fetch("FRONTEND_URL", "https://moderaai.com")

  # Welcome email — sent immediately after successful signup
  # Called from: Api::V1::AuthController#signup
  def welcome(user)
    @user         = user
    @dashboard_url = "#{FRONTEND_URL}/dashboard"
    @features = [
      { icon: "🎯", title: "Manual Analysis",   desc: "Paste up to 50 comments and get instant AI classification" },
      { icon: "📺", title: "YouTube",           desc: "Connect your channel — auto-detect toxic comments on all videos" },
      { icon: "📸", title: "Instagram",         desc: "Moderate comments on all your posts automatically (Starter+)" },
      { icon: "💬", title: "Telegram Alerts",   desc: "Get real-time notifications when harmful comments are found (Pro+)" },
    ]

    mail(
      to:      @user.email,
      subject: "Welcome to ModeraAI 🎉 Your account is ready"
    )
  end

  # Forgot password email — sends a reset link with a signed token
  # Called from: Api::V1::AuthController#forgot_password
  def forgot_password(user, reset_token)
    @user      = user
    @reset_url = "#{FRONTEND_URL}/reset-password?token=#{reset_token}"
    @expires_in = "1 hour"

    mail(
      to:      @user.email,
      subject: "Reset your ModeraAI password"
    )
  end
end
