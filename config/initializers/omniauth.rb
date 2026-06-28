# # config/initializers/omniauth.rb
# require "omniauth-google-oauth2"

# module OmniAuth
#   module Strategies
#     class Youtube < OmniAuth::Strategies::GoogleOauth2
#       option :name, "youtube"

#       def initialize(app, *args, &block)
#         super
#         options.scope = [
#           "email",
#           "profile",
#           "https://www.googleapis.com/auth/youtube.readonly",
#           "https://www.googleapis.com/auth/youtube.force-ssl"
#         ].join(",")
#       end
#     end
#   end
# end

# OmniAuth.config.allowed_request_methods = [:get, :post]
# OmniAuth.config.silence_get_warning = true  # ← GET allow karo

# Rails.application.config.middleware.use OmniAuth::Builder do
#   provider :youtube,
#     ENV["GOOGLE_CLIENT_ID"],
#     ENV["GOOGLE_CLIENT_SECRET"],
#     access_type: "offline",
#     prompt: "consent",
#     callback_path: "/auth/youtube/callback",
#     # JWT token ko session mein save karo
#     setup: lambda { |env|
#       req = Rack::Request.new(env)
#       env["rack.session"][:user_token] = req.params["user_token"]
#     }
# end



require "omniauth-google-oauth2"

module OmniAuth
  module Strategies
    class Youtube < OmniAuth::Strategies::GoogleOauth2
      option :name, "youtube"

      def initialize(app, *args, &block)
        super

        options.scope = [
          "email",
          "profile",
          "https://www.googleapis.com/auth/youtube.readonly",
          "https://www.googleapis.com/auth/youtube.force-ssl"
        ].join(",")

        options.access_type = "offline"
        options.prompt = "consent"
      end
    end
  end
end

OmniAuth.config.allowed_request_methods = [ :get, :post ]
OmniAuth.config.silence_get_warning = true

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :youtube,
           ENV["GOOGLE_CLIENT_ID"],
           ENV["GOOGLE_CLIENT_SECRET"],
           callback_path: "/auth/youtube/callback",

           setup: lambda { |env|
             req = Rack::Request.new(env)

             env["rack.session"]["user_token"] =
               req.params["user_token"]
           }
end
