class Rack::Attack
  Rack::Attack.cache.store =
    if Rails.env.production?
      Rails.cache
    else
      ActiveSupport::Cache::MemoryStore.new
    end

  throttle("auth/login/ip", limit: 10, period: 1.minute) do |request|
    request.ip if request.post? && request.path == "/api/v1/login"
  end

  throttle("auth/login/email", limit: 5, period: 1.minute) do |request|
    if request.post? && request.path == "/api/v1/login"
      request.params["email"].to_s.downcase.strip.presence
    end
  end

  throttle("auth/signup/ip", limit: 5, period: 10.minutes) do |request|
    request.ip if request.post? && request.path == "/api/v1/signup"
  end

  throttle("auth/password-reset/ip", limit: 5, period: 10.minutes) do |request|
    if request.post? &&
       request.path.in?([ "/api/v1/forgot_password", "/api/v1/reset_password" ])
      request.ip
    end
  end

  throttle("comments/analyze/ip", limit: 30, period: 1.minute) do |request|
    request.ip if request.post? && request.path == "/api/v1/comments/analyze"
  end

  throttle("payments/write/ip", limit: 20, period: 1.minute) do |request|
    if request.post? &&
       request.path.in?([ "/api/v1/payments/create_subscription", "/api/v1/payments/verify" ])
      request.ip
    end
  end

  throttle("telegram/webhook/ip", limit: 120, period: 1.minute) do |request|
    request.ip if request.post? && request.path == "/telegram/webhook"
  end

  self.throttled_responder = lambda do |_request|
    [
      429,
      { "Content-Type" => "application/json" },
      [ { error: "Too many requests. Please try again later." }.to_json ]
    ]
  end
end
