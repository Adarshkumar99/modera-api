class AnalysisResultSerializer < ActiveModel::Serializer
  attributes :id, :label, :confidence, :reason, :detected_language, :created_at
end
