class JsonWebToken
  SECRET = ENV.fetch("JWT_SECRET_KEY")

  def self.encode(payload, exp = 7.days.from_now)
    payload[:exp] = exp.to_i
    JWT.encode(payload, SECRET, "HS256")
  end

  def self.decode(token)
    decoded = JWT.decode(token, SECRET, true, algorithm: "HS256")
    HashWithIndifferentAccess.new(decoded[0])
  rescue JWT::ExpiredSignature
    raise ExceptionHandler::ExpiredToken, "Token expired — please login again"
  rescue JWT::DecodeError => e
    raise ExceptionHandler::InvalidToken, e.message
  end
end