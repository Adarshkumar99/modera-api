Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      post   "signup",          to: "auth#signup"
      post   "login",           to: "auth#login"
      get    "me",              to: "auth#me"
      delete "logout",          to: "auth#logout"
      delete "account",         to: "auth#destroy"
      post   "forgot_password", to: "auth#forgot_password"
      post   "reset_password",  to: "auth#reset_password"

      get "youtube/auth_url", to: "youtube_auth#auth_url"
      get "youtube/videos",   to: "youtube#videos"
      get "youtube/comments", to: "youtube#comments"
      delete "youtube/comments/:comment_id", to: "youtube#delete_comment"
      delete "youtube/disconnect", to: "youtube#disconnect"

      get "instagram/auth_url", to: "instagram_auth#auth_url"
      get "instagram/posts",    to: "instagram#posts"
      get "instagram/comments", to: "instagram#comments"
      delete "instagram/comments/:comment_id",      to: "instagram#delete_comment"
      post   "instagram/comments/:comment_id/hide", to: "instagram#hide_comment"
      delete "instagram/disconnect", to: "instagram#disconnect"

      resources :comments, only: [ :index, :show ] do
        collection do
          post :analyze
        end
        # User feedback — correct AI's label on a specific comment
        member do
          post :feedback, to: "feedback#create"
        end
      end

      # Flagged words dashboard — review words that keep getting corrected
      get   "feedback/flagged_words",              to: "feedback#flagged_words"
      patch "feedback/flagged_words/:id/approve",  to: "feedback#approve_word"
      patch "feedback/flagged_words/:id/reject",   to: "feedback#reject_word"

      # ── Payment routes (JWT auth required) ──
      scope :payments do
        post   "create_subscription", to: "payments#create_subscription"
        post   "verify",              to: "payments#verify"
        delete "cancel",              to: "payments#cancel"
        get    "status",              to: "payments#status"
      end
    end
  end

  # ── Razorpay Webhook (NO JWT — Razorpay directly POST karta hai) ──
  post "/api/v1/webhooks/razorpay", to: "api/v1/webhooks#razorpay"

  get  "/auth/instagram/callback", to: "api/v1/instagram_auth#callback"
  post "/telegram/webhook",        to: "telegram#webhook"
  get  "/auth/youtube/callback",   to: "api/v1/youtube_auth#callback"
  get  "/auth/failure",            to: "api/v1/youtube_auth#failure"
  get  "/health", to: proc { [ 200, {}, [ { status: "ok" }.to_json ] ] }

  if Rails.env.development?
    mount RailsPgExtrasMcp::App.build => "/pg-extras-mcp"
  end
end
