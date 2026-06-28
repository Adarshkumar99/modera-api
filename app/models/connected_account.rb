class ConnectedAccount < ApplicationRecord
  belongs_to :user

  PROVIDERS = %w[youtube instagram telegram].freeze

  validates :provider,     inclusion: { in: PROVIDERS }
  validates :provider_uid, presence: true
  validates :user_id,      uniqueness: { scope: :provider,
                           message: "already connected to this platform" }
end
