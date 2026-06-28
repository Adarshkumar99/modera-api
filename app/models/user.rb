class User < ApplicationRecord
  has_secure_password

  has_many :comments,            dependent: :destroy
  has_one  :subscription,        dependent: :destroy
  has_many :connected_accounts,  dependent: :destroy

  PLANS = %w[free starter pro agency].freeze

  # Monthly comment-analysis limit per plan.
  # Single source of truth — previously duplicated in CommentsController
  # and UserSerializer with slightly different "unlimited" representations.
  PLAN_LIMITS = {
    "free"    => 50,
    "starter" => 500,
    "pro"     => 10_000,
    "agency"  => Float::INFINITY
  }.freeze

  validates :email,               presence: true,
                                  uniqueness: { case_sensitive: false },
                                  format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password,            length: { minimum: 10 }, allow_nil: true
  validates :plan,                inclusion: { in: PLANS }
  validates :monthly_usage_count, numericality: { greater_than_or_equal_to: 0 }

  before_save   :downcase_email
  before_create :set_usage_reset_date
  before_create :set_jti

  def invalidate_jti!
    update_column(:jti, SecureRandom.uuid)
  end

  # Numeric monthly limit for this user's plan (Float::INFINITY for agency)
  def monthly_limit
    PLAN_LIMITS[plan]
  end

  # JSON-friendly limit — "unlimited" string instead of Float::INFINITY
  def monthly_limit_display
    limit = monthly_limit
    limit == Float::INFINITY ? "unlimited" : limit
  end

  # How many more comments this user can analyze this month
  def remaining_quota
    monthly_limit - monthly_usage_count
  end

  # Clear stored YouTube credentials and mark the connection as needing
  # reconnect. Used both when a request hits an auth error (youtube_controller)
  # and when a background job's refresh token is revoked (youtube_moderation_job).
  def mark_youtube_needs_reconnect!
    update!(
      youtube_connection_status: "needs_reconnect",
      youtube_access_token:      nil,
      youtube_refresh_token:     nil,
      youtube_token_expires_at:  nil
    )
  end

  # ── Password Reset ──────────────────────────────────────────────────────

  # Generate a raw reset token, store its digest, set expiry
  # Returns the raw token (sent in email URL)
  def generate_reset_password_token!
    raw_token    = SecureRandom.urlsafe_base64(32)
    hashed_token = Digest::SHA256.hexdigest(raw_token)

    update_columns(
      reset_password_token:   hashed_token,
      reset_password_sent_at: Time.current
    )
    raw_token # return raw — only this goes into the email link
  end

  # Check if the reset token is still valid (within 1 hour)
  def reset_password_token_valid?
    reset_password_sent_at.present? &&
      reset_password_sent_at > 1.hour.ago
  end

  # Find user by raw token from URL — compares against stored digest
  def self.find_by_reset_token(raw_token)
    hashed = Digest::SHA256.hexdigest(raw_token.to_s)
    find_by(reset_password_token: hashed)
  end

  # Clear reset token after successful password change
  def clear_reset_password_token!
    update_columns(
      reset_password_token:   nil,
      reset_password_sent_at: nil
    )
  end

  private

  def downcase_email
    self.email = email.downcase
  end

  def set_usage_reset_date
    self.usage_reset_date = Date.today.next_month.beginning_of_month
  end

  def set_jti
    self.jti = SecureRandom.uuid
  end
end
