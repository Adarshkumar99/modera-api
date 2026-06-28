# Handles JWT encoding and decoding for user authentication
class JsonWebToken
  # Fetch secret key from env — raise error at boot if missing (fail fast)
  SECRET = ENV.fetch("JWT_SECRET_KEY")

  # Generate a signed JWT token for the given user
  def self.encode(user)
    payload = {
      user_id: user.id,   # To find the user on each request
      jti:     user.jti,  # Unique token ID — used to invalidate token on logout
      exp:     7.days.from_now.to_i # Token expires in 7 days (Unix timestamp)
    }

    # Sign the payload with HS256 algorithm using our secret key
    JWT.encode(payload, SECRET, "HS256")
  end

  # Verify and decode a JWT token — returns the authenticated user
  def self.decode(token)
    # Decode and verify signature — raises JWT::DecodeError if tampered
    # true = verify expiry automatically
    decoded = JWT.decode(token, SECRET, true, algorithm: "HS256")

    # decoded[0] = payload, decoded[1] = header
    # HashWithIndifferentAccess allows both string and symbol key access
    data = HashWithIndifferentAccess.new(decoded[0])

    # Find user from the user_id stored in token payload
    user = User.find_by(id: data[:user_id])
    raise ExceptionHandler::InvalidToken, "User not found" if user.nil?

    # JTI check — if user logged out, their jti rotates in DB
    # Old token's jti won't match DB jti → token is revoked
    raise ExceptionHandler::InvalidToken, "Token revoked — please login again" if user.jti != data[:jti]

    # Return authenticated user object to the caller
    user

  rescue JWT::ExpiredSignature
    # Token is valid but past its exp time
    raise ExceptionHandler::ExpiredToken, "Token expired — please login again"

  rescue JWT::DecodeError => e
    # Covers: invalid signature, malformed token, wrong algorithm, etc.
    raise ExceptionHandler::InvalidToken, e.message
  end
end
