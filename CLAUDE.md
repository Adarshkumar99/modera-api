# ModeraAI Backend (modera-api)

Rails 8.1 API for ModeraAI — an AI-powered comment moderation tool built for
Indian creators on YouTube, Instagram, and Telegram. Detects toxic comments,
spam, and hate speech in Hindi/Hinglish/regional Indian languages.

## Stack
- Rails 8.1 (API-only, `ActionController::API`)
- PostgreSQL
- Sidekiq + Redis (background jobs)
- JWT auth (`jti` column on users for token invalidation)
- ActiveModel::Serializer for JSON responses
- Razorpay (billing), Groq API (AI classification), Google/YouTube OAuth,
  Instagram Graph API, Telegram Bot API

## Architecture
- `app/controllers/api/v1/` — all API endpoints, namespaced
- `app/services/` — external integrations and business logic
  (`ai_classifier_service.rb`, `razorpay_service.rb`, `telegram_handler_service.rb`)
- `app/jobs/` — Sidekiq background jobs (YouTube/Instagram polling + moderation)
- `app/models/` — see schema below

## Core domain model
- `User` — has plan (`free`/`starter`/`pro`/`agency`), `monthly_usage_count`,
  `PLAN_LIMITS` hash, YouTube OAuth tokens stored directly on user
- `Comment` — polymorphic-ish: works for `manual`, `youtube`, `instagram`
  platforms via nullable `youtube_*`/`instagram_*` columns
- `AnalysisResult` — belongs to Comment, stores AI's `label`/`confidence`/`reason`
- `ConnectedAccount` — OAuth accounts (currently Instagram; YouTube uses
  columns directly on User instead — inconsistent, known tech debt)
- `CommentFeedback` — user corrections on AI's label (👍/👎 in dashboard)
- `FlaggedWord` — words that got corrected 3+ times, surfaced for review in
  `LOCAL_RULES` (see ai_classifier_service.rb)
- `Subscription` — Razorpay subscription state

## AI Classification (`app/services/ai_classifier_service.rb`)
Two-tier system:
1. `LOCAL_RULES` — hardcoded hash of confirmed gaaliyan/slurs across Hindi,
   Marathi, Punjabi, Gujarati, Bengali, Tamil, Telugu, Kannada, Malayalam,
   Bhojpuri. Checked first — instant match, zero API cost. Star-masking
   (`ch**iya`) is normalized before matching.
2. Groq API (`llama-3.1-8b-instant`) — used only when no local match. System
   prompt is tuned to be LENIENT: casual Hinglish ("bakwaas", "pagal", "saala")
   must NOT be flagged toxic — only actual gaaliyan or hate speech.

**Critical rule when editing LOCAL_RULES**: only add words that are
unambiguously abusive in ALL contexts. Casual/contextual words go through the
AI, never LOCAL_RULES, or they'll false-positive on everyday speech.

## Known patterns / gotchas
- Never return `status: :unauthorized` (401) for non-session errors (e.g.
  "YouTube token expired") — frontend's global axios interceptor treats ANY
  401 as session-expired and force-logs the user out. Use `422` instead, with
  a `code:` field the frontend can check (see `youtube_controller.rb`).
- AI API calls (Groq) must happen OUTSIDE `ActiveRecord::Base.transaction` —
  don't hold a DB connection/lock open during slow external HTTP calls.
- `/api/v1/comments/analyze` caps at 50 comments per request (plan quota
  batching) — frontend chunks larger batches itself.
- Moderation jobs (`youtube_moderation_job.rb`, `instagram_moderation_job.rb`)
  must preload existing comment IDs via `pluck` BEFORE the loop — never call
  `Comment.exists?` per-comment inside a loop (N+1).
- `rack-attack` throttles login/signup/analyze endpoints — see
  `config/initializers/rack_attack.rb`.
- Telegram webhook requires `X-Telegram-Bot-Api-Secret-Token` header match
  against `TELEGRAM_WEBHOOK_SECRET` env var (see `telegram_controller.rb`).

## Conventions
- Controllers: thin, rescue with generic error messages to client (never leak
  `e.message` from gems/SQL), log full error server-side via `Rails.logger.error`.
- All money/plan logic centralized in `User::PLAN_LIMITS` — never duplicate
  plan limit hashes elsewhere.
- Indexes: any column used in a `find_by`/`where` inside a hot path (webhooks,
  OAuth callbacks, job loops) must be indexed — check `db/schema.rb` before
  assuming a query is fast.

## Environment
Secrets live in `.env` (gitignored, never commit). Required keys: see
`.env.example`. Rotate any key that has ever been pasted into a chat/screenshot.
