class JsonWebToken
  SECRET = ENV.fetch("JWT_SECRET_KEY")

  def self.encode(user)
    payload = {
      user_id: user.id,
      jti:     user.jti,
      exp:     7.days.from_now.to_i
    }
    JWT.encode(payload, SECRET, "HS256")
  end

  def self.decode(token)
    decoded = JWT.decode(token, SECRET, true, algorithm: "HS256")
    data    = HashWithIndifferentAccess.new(decoded[0])

    user = User.find_by(id: data[:user_id])

    raise ExceptionHandler::InvalidToken, "User not found" if user.nil?
    raise ExceptionHandler::InvalidToken, "Token revoked — please login again" if user.jti != data[:jti]

    user  # ← return user object
  rescue JWT::ExpiredSignature
    raise ExceptionHandler::ExpiredToken, "Token expired — please login again"
  rescue JWT::DecodeError => e
    raise ExceptionHandler::InvalidToken, e.message
  end
end