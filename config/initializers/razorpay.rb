# Razorpay global configuration
# App boot hote waqt ek baar setup hota hai
Razorpay.setup(
  ENV.fetch("RAZORPAY_KEY_ID"),
  ENV.fetch("RAZORPAY_KEY_SECRET")
)

# config/initializers/razorpay.rb
# Naye client-based approach me global setup ki zaroorat nahi hai.
# RazorpayService apna client banata hai — ye file empty rakh sakte ho
# ya hata bhi sakte ho.
