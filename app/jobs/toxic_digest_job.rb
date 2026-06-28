# Runs daily at 9 AM — sends toxic comment summary to all paid users
# Skips users who had zero toxic comments removed in the last 24 hours
class ToxicDigestJob < ApplicationJob
  queue_as :default

  def perform
    User.where.not(plan: "free").find_each do |user|
      since = 24.hours.ago

      # Fetch all auto-deleted comments in the last 24 hours for this user
      deleted_comments = Comment.where(
        user:         user,
        auto_deleted: true
      ).where("updated_at >= ?", since)

      # Skip users with no toxic activity — no point sending an empty report
      next if deleted_comments.empty?

      stats = {
        period:         "today",
        total_analyzed: Comment.where(user: user).where("created_at >= ?", since).count,
        toxic_deleted:  deleted_comments.count,
        platforms:      deleted_comments.group(:platform).count,
        top_labels:     AnalysisResult
                          .joins(:comment)
                          .where(comments: { user: user, auto_deleted: true })
                          .where("analysis_results.created_at >= ?", since)
                          .group(:label)
                          .count
      }

      UserMailer.toxic_digest(user, stats).deliver_later
    end
  end
end
