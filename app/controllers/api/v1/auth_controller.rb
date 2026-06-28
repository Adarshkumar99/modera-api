# Handles user authentication — signup, login, logout, and account management
class Api::V1::AuthController < ApplicationController
  # These actions are public — no JWT token required
  skip_before_action :authenticate_request, only: [ :login, :signup, :forgot_password, :reset_password ]

  # POST /api/v1/signup
  # Create a new user account and return a JWT token
  def signup
    user = User.new(signup_params)

    if user.save
      # Generate JWT token immediately so user is logged in after signup
      token = JsonWebToken.encode(user)

      # Send welcome email in background so signup response is instant
      UserMailer.welcome(user).deliver_later

      render json: {
        message: "Account created successfully",
        token:   token,
        user:    UserSerializer.new(user).as_json
      }, status: :created
    else
      # Return all validation errors (e.g. email taken, password too short)
      render json: { errors: user.errors.full_messages },
             status: :unprocessable_entity
    end
  end

  # POST /api/v1/login
  # Verify credentials and return a JWT token
  def login
    # Downcase email to handle case-insensitive login
    user = User.find_by(email: params[:email]&.downcase)

    # authenticate() is from has_secure_password — checks bcrypt password hash
    if user&.authenticate(params[:password])
      token = JsonWebToken.encode(user)

      render json: {
        message: "Logged in successfully",
        token:   token,
        user:    UserSerializer.new(user).as_json
      }, status: :ok
    else
      # Same error for both wrong email and wrong password (security best practice)
      render json: { error: "Invalid email or password" },
             status: :unauthorized
    end
  end

  # GET /api/v1/me
  # Return currently logged-in user's profile (requires valid JWT)
  def me
    render json: {
      user: UserSerializer.new(current_user).as_json
    }, status: :ok
  end

  # DELETE /api/v1/logout
  # Invalidate the current JWT so it can't be reused
  def logout
    # Rotates the JTI (JWT ID) in DB — old tokens are rejected on next request
    current_user.invalidate_jti!
    render json: { message: "Logged out successfully" }, status: :ok
  end

  # DELETE /api/v1/account
  # Permanently delete the user's account and all associated data
  def destroy
    # destroy! raises exception if deletion fails (e.g. DB constraint)
    current_user.destroy!
    render json: { message: "Account deleted successfully" }, status: :ok
  end

  # POST /api/v1/forgot_password
  # Send a password reset email if the account exists
  def forgot_password
    user = User.find_by(email: params[:email]&.downcase&.strip)

    # Always return 200 — prevents email enumeration attacks
    # (attacker can't tell if email exists or not)
    if user
      raw_token = user.generate_reset_password_token!
      UserMailer.forgot_password(user, raw_token).deliver_later
    end

    render json: {
      message: "If an account exists for that email, a reset link has been sent."
    }, status: :ok
  end

  # POST /api/v1/reset_password
  # Verify token and set new password
  def reset_password
    user = User.find_by_reset_token(params[:token])

    # Token not found in DB
    if user.nil?
      return render json: { error: "Invalid or expired reset link." },
                    status: :unprocessable_entity
    end

    # Token expired (older than 1 hour)
    unless user.reset_password_token_valid?
      return render json: { error: "This reset link has expired. Please request a new one." },
                    status: :unprocessable_entity
    end

    # Validate new password
    if params[:password].blank? || params[:password].length < 10
      return render json: { error: "Password must be at least 10 characters." },
                    status: :unprocessable_entity
    end

    # Update password and clear the reset token
    if user.update(password: params[:password])
      user.clear_reset_password_token!
      render json: { message: "Password updated successfully. You can now log in." }, status: :ok
    else
      render json: { error: user.errors.full_messages.first }, status: :unprocessable_entity
    end
  end

  private

  # Strong params — only allow safe fields for signup
  # Prevents mass assignment attacks (e.g. user setting their own plan/role)
  def signup_params
    params.permit(:name, :email, :password)
  end
end
