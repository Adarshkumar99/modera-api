# Runs daily at 10 AM — warns users whose subscription expires in exactly 3 days
# Gives users enough time to renew before auto-moderation stops
class SubscriptionExpiryReminderJob < ApplicationJob
  queue_as :default

  def perform
    target_date = Date.today + 3.days

    # Find all active subscriptions expiring in exactly 3 days
    expiring_soon = Subscription.where(
      status:             "active",
      current_period_end: target_date.beginning_of_day..target_date.end_of_day
    ).includes(:user)

    expiring_soon.each do |subscription|
      days_left = (subscription.current_period_end.to_date - Date.today).to_i
      UserMailer.subscription_expiry(subscription.user, days_left).deliver_later
    end
  end
end
