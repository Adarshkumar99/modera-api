require "telegram/bot"

# Handles incoming Telegram webhook requests
class TelegramController < ApplicationController
  # Telegram calls this endpoint directly — no JWT token available
  skip_before_action :authenticate_request

  # Verify Telegram's secret token before doing anything else.
  # Without this, anyone could POST fake updates to this endpoint and
  # trigger AI analysis (paid Groq API calls) — a cost-abuse / DoS vector.
  before_action :verify_telegram_secret!

  # POST /telegram/webhook
  # Telegram sends every message/event here as a JSON payload
  def webhook
    # params        — Rails params object from Telegram's JSON payload
    # to_unsafe_h   — Convert ActionController::Parameters to plain Ruby Hash
    #                 (unsafe = allows all keys, needed since we don't permit specific fields)
    # deep_symbolize_keys — Convert all string keys to symbols recursively
    #                       e.g. { "message" => { "text" => "hi" } }
    #                       becomes { message: { text: "hi" } }
    TelegramHandlerService.new(params.to_unsafe_h.deep_symbolize_keys).handle

    # Always return 200 OK to Telegram — if we don't, Telegram will keep retrying
    head :ok
  end

  private

  # Telegram sends back whatever secret_token we registered via setWebhook
  # in the "X-Telegram-Bot-Api-Secret-Token" header on every request.
  # If TELEGRAM_WEBHOOK_SECRET isn't configured, skip the check (dev mode)
  # but log a warning so it doesn't go unnoticed.
  def verify_telegram_secret!
    expected = ENV["TELEGRAM_WEBHOOK_SECRET"]

    if expected.blank?
      Rails.logger.warn "TELEGRAM_WEBHOOK_SECRET not set — webhook is unauthenticated!"
      return
    end

    received = request.headers["X-Telegram-Bot-Api-Secret-Token"]

    unless ActiveSupport::SecurityUtils.secure_compare(expected, received.to_s)
      head :unauthorized
    end
  end
end