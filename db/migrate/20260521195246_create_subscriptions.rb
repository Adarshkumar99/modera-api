class CreateSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :subscriptions do |t|
      t.references :user,                null: false, foreign_key: true
      t.string     :razorpay_sub_id
      t.string     :razorpay_payment_id
      t.string     :status,              null: false, default: "inactive"
      t.date       :current_period_end
      t.timestamps
    end
  end
end
