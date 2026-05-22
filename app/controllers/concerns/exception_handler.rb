module ExceptionHandler
  extend ActiveSupport::Concern

  # Custom error classes
  class InvalidToken < StandardError; end
  class ExpiredToken  < StandardError; end
  class Unauthorized  < StandardError; end

  included do
    rescue_from ExceptionHandler::InvalidToken do |e|
      render json: { error: e.message }, status: :unauthorized
    end

    rescue_from ExceptionHandler::ExpiredToken do |e|
      render json: { error: e.message }, status: :unauthorized
    end

    rescue_from ExceptionHandler::Unauthorized do |e|
      render json: { error: e.message }, status: :unauthorized
    end

    rescue_from ActiveRecord::RecordNotFound do |e|
      render json: { error: e.message }, status: :not_found
    end

    rescue_from ActiveRecord::RecordInvalid do |e|
      render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
    end
  end
end