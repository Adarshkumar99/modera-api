class UserSerializer < ActiveModel::Serializer
  attributes :id, :name, :email, :plan, :created_at

  attribute :usage do
    {
      used:      object.monthly_usage_count,
      limit:     plan_limit(object.plan),
      resets_at: object.usage_reset_date
    }
  end

  private

  PLAN_LIMITS = {
    "free"    => 50,
    "starter" => 500,
    "pro"     => 10_000,
    "agency"  => "unlimited"
  }.freeze

  def plan_limit(plan)
    PLAN_LIMITS[plan]
  end
end