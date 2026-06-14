# Razorpay webhook controller
# Razorpay directly yahan POST karta hai jab koi event hota hai
# Ye ApplicationController se inherit NAHI karta — JWT auth nahi chahiye yahan
class Api::V1::WebhooksController < ActionController::API

  # POST /api/v1/webhooks/razorpay
  def razorpay
    payload   = request.body.read
    signature = request.headers["X-Razorpay-Signature"]

    # Pehle signature verify karo — fake webhook reject karo
    unless valid_signature?(payload, signature)
      Rails.logger.warn "Invalid Razorpay webhook signature received"
      return render json: { error: "Invalid signature" }, status: :unauthorized
    end

    event = JSON.parse(payload)
    handle_event(event)

    render json: { status: "ok" }, status: :ok

  rescue JSON::ParserError
    render json: { error: "Invalid JSON payload" }, status: :bad_request
  end

  private

  def valid_signature?(payload, signature)
    return false if signature.blank?

    RazorpayService.verify_webhook_signature(
      body:      payload,
      signature: signature
    )
  end

  def handle_event(event)
    event_type = event.dig("event")

    Rails.logger.info "Razorpay webhook received: #{event_type}"

    case event_type

    # ── Payment successful (subscription ka pehla ya renewal payment) ──
    when "subscription.charged"
      handle_subscription_charged(event)

    # ── Subscription activate hui ──
    when "subscription.activated"
      handle_subscription_activated(event)

    # ── Payment fail hua ──
    when "payment.failed"
      handle_payment_failed(event)

    # ── Subscription cancel hui ──
    when "subscription.cancelled"
      handle_subscription_cancelled(event)

    # ── Subscription complete (all cycles done) ──
    when "subscription.completed"
      handle_subscription_completed(event)

    else
      Rails.logger.info "Unhandled webhook event: #{event_type}"
    end
  end

  # ── Subscription payment successful — period extend karo ──
  def handle_subscription_charged(event)
    sub_id       = event.dig("payload", "subscription", "entity", "id")
    payment_id   = event.dig("payload", "payment", "entity", "id")
    period_end   = event.dig("payload", "subscription", "entity", "current_end")

    subscription = Subscription.find_by(razorpay_sub_id: sub_id)
    return unless subscription

    subscription.update!(
      status:             "active",
      razorpay_payment_id: payment_id,
      current_period_end: Time.at(period_end).to_date
    )

    Rails.logger.info "Subscription charged: #{sub_id} | User: #{subscription.user_id}"
  end

  # ── Subscription activate hui ──
  def handle_subscription_activated(event)
    sub_id = event.dig("payload", "subscription", "entity", "id")
    subscription = Subscription.find_by(razorpay_sub_id: sub_id)
    return unless subscription

    subscription.update!(status: "active")
  end

  # ── Payment fail ──
  def handle_payment_failed(event)
    payment_entity = event.dig("payload", "payment", "entity")
    sub_id         = payment_entity&.dig("subscription_id")
    return unless sub_id

    subscription = Subscription.find_by(razorpay_sub_id: sub_id)
    return unless subscription

    subscription.update!(status: "past_due")
    subscription.user.update!(plan: "free")

    Rails.logger.warn "Payment failed for subscription: #{sub_id}"
  end

  # ── Subscription cancel ──
  def handle_subscription_cancelled(event)
    sub_id = event.dig("payload", "subscription", "entity", "id")
    subscription = Subscription.find_by(razorpay_sub_id: sub_id)
    return unless subscription

    subscription.update!(status: "cancelled")
    subscription.user.update!(plan: "free")
  end

  # ── Subscription complete (12 months done) ──
  def handle_subscription_completed(event)
    sub_id = event.dig("payload", "subscription", "entity", "id")
    subscription = Subscription.find_by(razorpay_sub_id: sub_id)
    return unless subscription

    subscription.update!(status: "cancelled")
    subscription.user.update!(plan: "free")
  end
end
