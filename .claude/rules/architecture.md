# Architecture — modera-api

## Layer responsibilities

**Controllers** (`app/controllers/api/v1/`) — thin. Parse params, call a
service/model, render JSON. No business logic, no direct external API calls
(those belong in `app/services/`).

**Services** (`app/services/`) — all external integration and non-trivial
business logic lives here:
- `ai_classifier_service.rb` — comment classification (local rules + Groq)
- `razorpay_service.rb` — subscription/payment logic
- `telegram_handler_service.rb` — Telegram bot command handling
- `json_web_token.rb` — JWT encode/decode

**Jobs** (`app/jobs/`) — Sidekiq background work, always idempotent (safe to
run twice without duplicating data):
- `youtube_all_users_job.rb` / `instagram_all_users_job.rb` — fan-out jobs,
  enqueue one moderation job per connected user
- `youtube_moderation_job.rb` / `instagram_moderation_job.rb` — per-user:
  fetch new comments, classify, save, mark as processed

**Models** (`app/models/`) — validations, scopes, simple instance methods
(e.g. `User#monthly_limit`, `User#mark_youtube_needs_reconnect!`). Avoid
putting service-style logic (HTTP calls, complex multi-step flows) directly
on models.

## Request flow example (manual comment analysis)

```
POST /api/v1/comments/analyze
  → Api::V1::CommentsController#analyze
    → validates input shape (array of strings, max 50)
    → check_usage_limit (private controller method, reads User::PLAN_LIMITS)
    → AiClassifierService.analyze(text) for each comment — OUTSIDE any transaction
    → ActiveRecord::Base.transaction do
        Comment.create! + AnalysisResult.create! for each
        current_user.increment!(:monthly_usage_count, ...)
      end
    → render json: { results:, usage: }
```

## Request flow example (YouTube polling — background)

```
YoutubeAllUsersJob (scheduled via sidekiq-cron)
  → finds all users with youtube_connection_status: "connected"
  → enqueues YoutubeModerationJob.perform_later(user.id) per user

YoutubeModerationJob#perform(user_id)
  → preload existing_comment_ids via .pluck (NOT per-comment exists? calls)
  → fetch latest videos/comments from YouTube API
  → for each new comment: AiClassifierService.analyze → Comment.create! →
    AnalysisResult.create! → mark comment "completed"
  → rescue Signet::AuthorizationError → User#mark_youtube_needs_reconnect!
```

## Auth flow

JWT-based, stateless. `User#jti` column allows token invalidation (logout
everywhere = regenerate jti). `JsonWebToken.decode` returns the `User` object
directly, not a payload hash — don't write `payload["user_id"]`.

## Status code convention (important, see CLAUDE.md root)

`401 Unauthorized` is reserved EXCLUSIVELY for "this JWT is invalid/expired" —
the frontend force-logs-out on any 401. Every other failure mode (platform
token expired, not connected, quota exceeded, validation failure) uses
`422 Unprocessable Entity` with a `code:` field, e.g.
`{ error: "...", code: "youtube_reconnect_required" }`.
