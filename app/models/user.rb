class User < ApplicationRecord
  has_secure_password

  has_many :comments,            dependent: :destroy
  has_one  :subscription,        dependent: :destroy
  has_many :connected_accounts,  dependent: :destroy

  PLANS = %w[free starter pro agency].freeze

  validates :email,               presence: true,
                                  uniqueness: { case_sensitive: false },
                                  format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :plan,                inclusion: { in: PLANS }
  validates :monthly_usage_count, numericality: { greater_than_or_equal_to: 0 }

  before_save   :downcase_email
  before_create :set_usage_reset_date
  before_create :set_jti

  def invalidate_jti!
    update_column(:jti, SecureRandom.uuid)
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