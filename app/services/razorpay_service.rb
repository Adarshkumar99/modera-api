class RazorpayService
  PLAN_MAP = {
    "starter" => ENV.fetch("RAZORPAY_PLAN_STARTER_ID"),
    "pro"     => ENV.fetch("RAZORPAY_PLAN_PRO_ID"),
    "agency"  => ENV.fetch("RAZORPAY_PLAN_AGENCY_ID")
  }.freeze

  def self.create_subscription(plan_name:, user:)
    plan_id = PLAN_MAP[plan_name]
    raise PaymentError, "Invalid plan: #{plan_name}" unless plan_id

    Razorpay::Subscription.create({
      plan_id:         plan_id,
      total_count:     12,
      quantity:        1,
      customer_notify: 1,
      notes: {
        user_id:    user.id,
        user_email: user.email,
        plan:       plan_name
      }
    })
  rescue Razorpay::Error => e
    Rails.logger.error "Razorpay subscription creation failed: #{e.class} #{e.message}"
    raise PaymentError, "Unable to create the subscription."
  end

  def self.verify_webhook_signature(body:, signature:)
    Razorpay::Utility.verify_webhook_signature(
      body, signature, ENV.fetch("RAZORPAY_WEBHOOK_SECRET")
    )
  rescue Razorpay::SignatureVerificationError
    false
  end

  def self.cancel_subscription(razorpay_sub_id:)
    Razorpay::Subscription.cancel(razorpay_sub_id, { cancel_at_cycle_end: 1 })
  rescue Razorpay::Error => e
    Rails.logger.error "Razorpay subscription cancellation failed: #{e.class} #{e.message}"
    raise PaymentError, "Unable to cancel the subscription."
  end

  class PaymentError < StandardError; end
end
