class AddPlanToSubscriptions < ActiveRecord::Migration[8.1]
  def change
    add_column :subscriptions, :plan, :string
  end
end
