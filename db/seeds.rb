# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

puts "Creating seed users..."

[
  { name: "Free User",    email: "free@siftly.in",    plan: "free"    },
  { name: "Starter User", email: "starter@siftly.in", plan: "starter" },
  { name: "Pro User",     email: "pro@siftly.in",      plan: "pro"     },
  { name: "Agency User",  email: "agency@siftly.in",   plan: "agency"  }
].each do |attrs|
  user = User.find_or_create_by(email: attrs[:email]) do |u|
    u.name     = attrs[:name]
    u.plan     = attrs[:plan]
    u.password = "password123"
  end
  puts "  #{user.plan} user: #{user.email}"
end

puts "Done! #{User.count} users created."
