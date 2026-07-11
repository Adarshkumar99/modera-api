# ModeraAI — API

The Ruby on Rails API powering **ModeraAI**, an AI comment-moderation platform built for Indian content creators on YouTube, Instagram, and Telegram. It classifies comments in real time — with native understanding of Hindi, English, Hinglish, and several regional Indian languages — and gives creators the tools to remove abuse, spam, and hate speech automatically.

![Ruby on Rails](https://img.shields.io/badge/Rails-8.1-CC0000?logo=rubyonrails&logoColor=white)
![Ruby](https://img.shields.io/badge/Ruby-3.x-CC342D?logo=ruby&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-database-336791?logo=postgresql&logoColor=white)
![Sidekiq](https://img.shields.io/badge/Sidekiq-background%20jobs-B1361E)
![Razorpay](https://img.shields.io/badge/Razorpay-billing-02042B?logo=razorpay&logoColor=white)
![CI](https://github.com/Adarshkumar99/modera-api/actions/workflows/ci.yml/badge.svg)

---

## Overview

ModeraAI connects to a creator's YouTube channel, Instagram account, or Telegram bot, pulls in their comments, and classifies each one using a hybrid detection pipeline: an instant local keyword pass across ten Indian languages, backed by an LLM call for anything that needs contextual judgment. Flagged comments can be deleted, hidden, or reviewed directly from the dashboard, and the whole system runs on JWT authentication, background job processing, and Razorpay-powered subscriptions.

---

## Features

- **Multi-Platform Comment Ingestion**
  - YouTube — OAuth-connected channel, pulls videos and comment threads, supports comment deletion
  - Instagram — OAuth-connected account, pulls posts and comments, supports delete and hide actions
  - Telegram — bot webhook integration, with a secret-token check on every incoming request to prevent spoofed/abusive calls

- **AI-Powered Classification (`AiClassifierService`)**
  - Local, zero-latency keyword matching across Hindi, English, Hinglish, Marathi, Punjabi, Gujarati, Bengali, Tamil, Telugu, Kannada, Malayalam, and Bhojpuri
  - Falls back to an LLM (Groq, Llama 3.1) for anything the local rules can't confidently classify, using a prompt tuned specifically for casual Indian internet language
  - Five-way classification: `safe`, `toxic`, `hate_speech`, `spam`, `warning`
  - Handles obfuscation such as star-masked profanity (`ch**iya`) and spacing/hyphen variants
  - Language auto-detection per comment

- **Continuous Moderation**
  - Background jobs (Sidekiq + `sidekiq-cron`) periodically re-scan connected accounts for new comments across all users
  - Automatic reconnect handling when a platform token is revoked or expires
  - Toxic comment digest job for periodic summaries

- **Feedback Loop & Flagged Words**
  - Users can correct an AI-assigned label on any comment
  - Repeated corrections on the same word/phrase surface it on a review dashboard, where it can be approved or rejected as a new local rule — improving classification accuracy over time without a full model retrain

- **Authentication & Accounts**
  - Stateless JWT authentication with per-user token invalidation (`jti` rotation) on logout
  - Secure password reset flow using hashed, time-limited tokens (no raw tokens stored)
  - Plan-based usage limits (`free`, `starter`, `pro`, `agency`) enforced per month, with automatic usage reset scheduling

- **Billing**
  - Razorpay subscription integration — create, verify, and cancel subscriptions
  - Signature-verified webhook endpoint for asynchronous payment events
  - Scheduled reminder job for upcoming subscription expiry

- **Security & Reliability**
  - Rate limiting (`rack-attack`) on authentication and AI-analysis endpoints to prevent brute-force and cost-abuse
  - Telegram webhook requests verified via constant-time secret comparison
  - Automated dependency updates (Dependabot) and CI pipeline (tests, linting, security scanning)

---

## Tech Stack

| Layer                | Technology                                         |
|------------------------|-------------------------------------------------------|
| Framework             | Ruby on Rails 8 (API mode)                             |
| Database              | PostgreSQL                                              |
| Authentication        | JWT (`jwt`, `bcrypt`)                                    |
| Background Jobs       | Sidekiq, Sidekiq Cron, Redis                              |
| Caching / Queue / Cable | Solid Cache, Solid Queue, Solid Cable                     |
| AI Classification     | Custom Ruby rule engine + Groq (Llama 3.1) API              |
| Platform Integrations | YouTube Data API, Instagram Graph API, Telegram Bot API      |
| Payments              | Razorpay                                                       |
| Rate Limiting          | rack-attack                                                     |
| Serialization          | Active Model Serializers                                         |
| Pagination             | Kaminari                                                          |
| Testing                | RSpec, FactoryBot, Faker                                            |
| Security Scanning      | Brakeman, bundler-audit                                               |
| Containerization        | Docker                                                                 |
| Deployment              | Kamal                                                                    |
| CI/CD                    | GitHub Actions, Dependabot                                                |

---

## Project Structure

```
modera-api/
├── app/
│   ├── controllers/api/v1/    # Auth, comments, feedback, YouTube, Instagram, payments, webhooks
│   ├── controllers/            # TelegramController (bot webhook)
│   ├── models/                  # User, Comment, AnalysisResult, CommentFeedback, FlaggedWord,
│   │                               Subscription, ConnectedAccount
│   ├── jobs/                     # Scheduled/background moderation and billing jobs
│   ├── services/                  # AiClassifierService, JsonWebToken, RazorpayService,
│   │                                 TelegramHandlerService
│   └── serializers/                 # API response shaping (Active Model Serializers)
├── config/
│   ├── routes.rb                     # API routes, OAuth callbacks, webhooks
│   └── deploy.yml                     # Kamal deployment configuration
├── db/                                  # Migrations and schema
└── spec/                                 # RSpec test suite
```

---

## Getting Started

### Prerequisites
- Ruby 3.x
- PostgreSQL
- Redis (for Sidekiq)

### 1. Clone and install dependencies

```bash
git clone https://github.com/Adarshkumar99/modera-api.git
cd modera-api
bundle install
```

### 2. Configure environment variables

Create a `.env` file in the project root:

```env
DATABASE_URL=postgres://user:password@localhost:5432/modera_api_development
REDIS_URL=redis://localhost:6379/0

JWT_SECRET_KEY=your_jwt_secret

GOOGLE_CLIENT_ID=your_google_oauth_client_id
GOOGLE_CLIENT_SECRET=your_google_oauth_client_secret

INSTAGRAM_APP_ID=your_instagram_app_id
INSTAGRAM_APP_SECRET=your_instagram_app_secret

TELEGRAM_BOT_TOKEN=your_telegram_bot_token
TELEGRAM_WEBHOOK_SECRET=your_telegram_webhook_secret

GROQ_API_KEY=your_groq_api_key

RAZORPAY_KEY_ID=your_razorpay_key_id
RAZORPAY_KEY_SECRET=your_razorpay_key_secret
RAZORPAY_WEBHOOK_SECRET=your_razorpay_webhook_secret
```

### 3. Set up the database

```bash
bin/rails db:create db:migrate
```

### 4. Start the server

```bash
bin/rails server
```

Run Sidekiq in a separate process for background moderation jobs:

```bash
bundle exec sidekiq
```

The API will be available at `http://localhost:3000/`.

---

## Running Tests

```bash
bundle exec rspec
```

The test suite uses RSpec with FactoryBot for fixtures and Faker for realistic sample data.

---

## Key API Endpoints

| Method | Endpoint                                   | Description                                  |
|--------|-----------------------------------------------|--------------------------------------------------|
| POST   | `/api/v1/signup`                                | Register a new user                                 |
| POST   | `/api/v1/login`                                  | Authenticate and receive a JWT                         |
| GET    | `/api/v1/me`                                      | Get the current authenticated user                       |
| POST   | `/api/v1/forgot_password`                          | Request a password reset email                             |
| GET    | `/api/v1/youtube/auth_url`                          | Start the YouTube OAuth connection flow                       |
| GET    | `/api/v1/youtube/comments`                           | Fetch comments from a connected YouTube channel                  |
| GET    | `/api/v1/instagram/auth_url`                          | Start the Instagram OAuth connection flow                          |
| GET    | `/api/v1/instagram/comments`                           | Fetch comments from a connected Instagram account                    |
| POST   | `/api/v1/comments/analyze`                              | Run AI classification on a comment                                     |
| POST   | `/api/v1/comments/:id/feedback`                           | Submit a correction to an AI-assigned label                              |
| GET    | `/api/v1/feedback/flagged_words`                            | Review words repeatedly flagged by user corrections                        |
| POST   | `/api/v1/payments/create_subscription`                        | Start a Razorpay subscription                                                 |
| POST   | `/telegram/webhook`                                             | Telegram bot webhook (signature-verified)                                        |
| POST   | `/api/v1/webhooks/razorpay`                                      | Razorpay payment webhook (signature-verified)                                       |

---

## Deployment

The application ships as a Docker image and is configured for deployment via [Kamal](https://kamal-deploy.org) (`config/deploy.yml`), with health checks exposed at `/health`.

---

## Roadmap

- [ ] Superadmin dashboard for platform-wide user and usage oversight
- [ ] Expanded local-rule coverage for additional regional languages
- [ ] Configurable per-creator moderation rules
- [ ] Analytics dashboard for moderation trends over time

---

## Author

**Adarsh Kumar**
- GitHub: [@Adarshkumar99](https://github.com/Adarshkumar99)
