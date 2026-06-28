class CommentSerializer < ActiveModel::Serializer
  attributes :id, :raw_text, :platform, :status, :created_at

  has_many :analysis_results
end
