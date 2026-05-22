class Api::V1::AuthController < ApplicationController
  skip_before_action :authenticate_request, only: [:login, :signup]

  # POST /api/v1/signup
  def signup
    user = User.new(signup_params)
    if user.save
      token = JsonWebToken.encode(user)
      render json: {
        message: "Account created successfully",
        token:   token,
        user:    UserSerializer.new(user).as_json
      }, status: :created
    else
      render json: { errors: user.errors.full_messages },
             status: :unprocessable_entity
    end
  end

  # POST /api/v1/login
  def login
    user = User.find_by(email: params[:email]&.downcase)
    if user&.authenticate(params[:password])
      token = JsonWebToken.encode(user)
      render json: {
        message: "Logged in successfully",
        token:   token,
        user:    UserSerializer.new(user).as_json
      }, status: :ok
    else
      render json: { error: "Invalid email or password" },
             status: :unauthorized
    end
  end

  # GET /api/v1/me
  def me
    render json: {
      user: UserSerializer.new(current_user).as_json
    }, status: :ok
  end

  # DELETE /api/v1/logout
  def logout
    current_user.invalidate_jti!
    render json: { message: "Logged out successfully" }, status: :ok
  end

  # DELETE /api/v1/account
  def destroy
    current_user.destroy!
    render json: { message: "Account deleted successfully" }, status: :ok
  end

  private

  def signup_params
    params.permit(:name, :email, :password)
  end
end