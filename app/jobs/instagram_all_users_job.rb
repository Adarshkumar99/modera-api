# app/jobs/instagram_all_users_job.rb
class InstagramAllUsersJob < ApplicationJob
  queue_as :default

  def perform
    connected_users = ConnectedAccount.where(provider: "instagram")
                                      .includes(:user)
                                      .map(&:user)
                                      .uniq

    Rails.logger.info "=== InstagramAllUsersJob: #{connected_users.count} users ==="

    connected_users.each do |user|
      InstagramModerationJob.perform_later(user.id)
    end
  end
end
