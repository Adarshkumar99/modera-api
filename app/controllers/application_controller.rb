class ApplicationController < ActionController::API
  include ExceptionHandler

  before_action :authenticate_request

  private

  def authenticate_request
    token = request.headers["Authorization"]&.split(" ")&.last
    raise ExceptionHandler::InvalidToken, "Token missing" if token.blank?

    @current_user = JsonWebToken.decode(token)  # directly get user
  end

  def current_user
    @current_user
  end
end
