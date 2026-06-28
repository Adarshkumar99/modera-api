class YoutubeAllUsersJob < ApplicationJob
  queue_as :default

  def perform
    User.where.not(youtube_access_token: nil).find_each do |user|
      YoutubeModerationJob.perform_later(user.id)
    end
  end
end
