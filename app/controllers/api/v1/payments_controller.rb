# Payments controller — subscription create, verify, cancel
class Api::V1::PaymentsController < ApplicationController
  # POST /api/v1/payments/create_subscription
  # Frontend se plan name aata hai → Razorpay subscription banao
  def create_subscription
    plan = params[:plan]

    # Free plan ke liye payment nahi chahiye
    return render json: { error: "Free plan ke liye payment nahi lagti" },
                  status: :bad_request if plan == "free"

    unless User::PLANS.include?(plan)
      return render json: { error: "Invalid plan: #{plan}" },
                    status: :bad_request
    end

    subscription = RazorpayService.create_subscription(
      plan_name: plan,
      user:      current_user
    )

    local_subscription = current_user.subscription || current_user.build_subscription
    local_subscription.update!(
      razorpay_sub_id: subscription.id,
      plan:            plan,
      status:          "inactive"
    )

    render json: {
      subscription_id: subscription.id,
      key_id:          ENV.fetch("RAZORPAY_KEY_ID")
    }, status: :ok

  rescue RazorpayService::PaymentError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # POST /api/v1/payments/verify
  # Frontend se payment complete hone ke baad verify karo
  def verify
    razorpay_payment_id    = params[:razorpay_payment_id]
    razorpay_subscription_id = params[:razorpay_subscription_id]
    razorpay_signature     = params[:razorpay_signature]

    subscription = current_user.subscription
    unless subscription&.razorpay_sub_id == razorpay_subscription_id &&
           subscription.plan.present?
      return render json: { error: "Subscription does not match this account." },
                    status: :unprocessable_entity
    end

    # Signature verify karo — tamper check
    # Subscription payments ke liye signature formula gem se alag hai:
    # HMAC-SHA256(payment_id + "|" + subscription_id, key_secret)
    payload   = "#{razorpay_payment_id}|#{razorpay_subscription_id}"
    expected  = OpenSSL::HMAC.hexdigest(
      "SHA256",
      ENV.fetch("RAZORPAY_KEY_SECRET"),
      payload
    )
    supplied_signature = razorpay_signature.to_s
    valid = supplied_signature.bytesize == expected.bytesize &&
            ActiveSupport::SecurityUtils.secure_compare(expected, supplied_signature)

    unless valid
      return render json: { error: "Invalid payment signature — possible fraud" },
                    status: :unauthorized
    end

    # DB update karo
    ActiveRecord::Base.transaction do
      subscription.update!(
        razorpay_payment_id: razorpay_payment_id,
        status:             "active",
        current_period_end: 1.month.from_now.to_date
      )

      # User ka plan upgrade karo
      current_user.update!(plan: subscription.plan)
    end

    render json: {
      message: "Payment successful! Plan upgraded to #{subscription.plan}",
      plan:    current_user.plan
    }, status: :ok

  rescue ActiveRecord::RecordInvalid => e
    render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
  end

  # DELETE /api/v1/payments/cancel
  # User subscription cancel karna chahta hai
  def cancel
    subscription = current_user.subscription

    if subscription.nil? || subscription.status != "active"
      return render json: { error: "Koi active subscription nahi hai" },
                    status: :bad_request
    end

    # Razorpay pe cancel karo (cycle end pe cancel hoga — turant nahi)
    RazorpayService.cancel_subscription(
      razorpay_sub_id: subscription.razorpay_sub_id
    )

    # DB mein mark karo
    subscription.update!(status: "cancelled")
    current_user.update!(plan: "free")

    render json: {
      message: "Subscription cancel ho gayi. Current period tak access rahega.",
      plan:    "free"
    }, status: :ok

  rescue RazorpayService::PaymentError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # GET /api/v1/payments/status
  # Current user ka subscription status
  def status
    subscription = current_user.subscription

    if subscription.nil?
      return render json: {
        plan:   current_user.plan,
        status: "inactive",
        subscription: nil
      }, status: :ok
    end

    render json: {
      plan:   current_user.plan,
      status: subscription.status,
      subscription: {
        razorpay_sub_id:    subscription.razorpay_sub_id,
        current_period_end: subscription.current_period_end,
        status:             subscription.status
      }
    }, status: :ok
  end
end
