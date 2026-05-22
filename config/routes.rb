Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  namespace :api do
    namespace :v1 do
      post   "signup", to: "auth#signup"
      post   "login",  to: "auth#login"
      get    "me",     to: "auth#me"
      delete "logout",  to: "auth#logout"
      delete "account", to: "auth#destroy"
    end
  end
  get "/health", to: proc { [200, {}, [{ status: "ok" }.to_json]] }
  # Defines the root path route ("/")
  # root "posts#index"
end
