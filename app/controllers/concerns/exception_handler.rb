# Centralized error handling — included in ApplicationController
# Catches common errors across ALL controllers automatically
module ExceptionHandler
  extend ActiveSupport::Concern

  # ── Custom error classes for JWT-related failures ──
  class InvalidToken  < StandardError; end # Token is malformed or tampered
  class ExpiredToken  < StandardError; end # Token has passed its expiry time
  class Unauthorized  < StandardError; end # User doesn't have permission

  included do
    # Malformed/invalid JWT — e.g. signature mismatch or bad format
    rescue_from ExceptionHandler::InvalidToken do
      render json: { error: "Invalid authentication token." }, status: :unauthorized
    end

    # Valid JWT but expired — user needs to log in again
    rescue_from ExceptionHandler::ExpiredToken do
      render json: { error: "Authentication token has expired." }, status: :unauthorized
    end

    # General unauthorized access — e.g. accessing another user's resource
    rescue_from ExceptionHandler::Unauthorized do |e|
      render json: { error: e.message }, status: :unauthorized
    end

    # DB record not found — e.g. Comment.find(999) where 999 doesn't exist
    rescue_from ActiveRecord::RecordNotFound do
      render json: { error: "Record not found." }, status: :not_found
    end

    # DB validation failed — e.g. create! or save! with invalid data
    # Returns all validation error messages as an array
    rescue_from ActiveRecord::RecordInvalid do |e|
      render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
    end

    # Razorpay payment errors
    rescue_from RazorpayService::PaymentError do |e|
      render json: { error: e.message }, status: :unprocessable_entity
    end
  end
end
