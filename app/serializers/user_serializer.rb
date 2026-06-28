class UserSerializer < ActiveModel::Serializer
  attributes :id, :name, :email, :plan,
             :youtube_channel_id, :youtube_channel_name

  attribute :usage do
    {
      used:      object.monthly_usage_count,
      limit:     object.monthly_limit_display,
      resets_at: object.usage_reset_date
    }
  end

  # Whether this user has a connected Instagram account
  attribute :instagram_connected do
    instagram_account.present?
  end

  # Instagram username from the connected account's raw_info (if any)
  attribute :instagram_username do
    instagram_account&.raw_info&.dig("username")
  end

  private

  def instagram_account
    @instagram_account ||= object.connected_accounts.find_by(provider: "instagram")
  end
end
