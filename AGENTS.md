# ModeraAI Backend Codex Guide

This is a Rails API for ModeraAI, an AI-powered comment moderation product for Indian creators on YouTube, Instagram, and Telegram. Follow these instructions when working in this repository.

## Work Style

- For every new feature, start in plan mode: understand the request, inspect relevant files, propose small steps, then implement only after the plan is clear.
- Keep changes scoped to the requested feature or bug. Do not refactor unrelated code while passing through.
- Preserve existing project guidance from `CLAUDE.md` and `.claude/`; this file is the Codex-facing summary, not a replacement.
- Never read, print, or commit `.env` contents. Use `.env.example` for required variable names.
- Prefer precise Rails conventions over new abstractions unless they remove real duplication.

## Project Stack

- Rails 8.1 API-only app
- PostgreSQL
- Sidekiq and Redis for background jobs
- JWT auth with `jti`
- ActiveModel::Serializer for JSON
- Razorpay, Groq, Google/YouTube OAuth, Instagram Graph API, Telegram Bot API

## Verification Commands

Use the narrowest useful check first:

```bash
bundle exec rspec
bin/rubocop
bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error
bin/bundler-audit
bin/ci
```

For small model/service/controller changes, run the relevant spec file when possible before the full suite.

## Feature Workflow

1. Restate the feature in concrete backend terms.
2. Identify touched routes, controllers, services, models, jobs, serializers, migrations, and specs.
3. Check existing patterns before adding a new one.
4. Implement the smallest working slice.
5. Add or update focused specs.
6. Run relevant checks.
7. Review the diff for security, API contract, and performance risks.

## Code Review Checklist

- Avoid N+1 queries in jobs, webhooks, OAuth callbacks, and list endpoints. Preload or bulk query before loops.
- Do not return `401 Unauthorized` for non-session failures. Platform errors like expired YouTube tokens should use `422` or another non-401 status with a machine-readable `code`.
- Do not wrap slow external API calls inside `ActiveRecord::Base.transaction`.
- Do not expose `e.message` from gems, SQL, or external APIs to clients. Log details server-side and return generic client-safe errors.
- Add indexes for new hot-path `find_by` or `where` columns.
- Keep plan limits centralized in `User::PLAN_LIMITS`.
- Keep controllers thin; push external integrations and business logic into services/jobs.

## Security Rules

- Never hardcode API keys, tokens, passwords, webhook secrets, or real fallback credentials.
- Any webhook handler must verify signatures or secret headers before processing.
- Use `ActiveSupport::SecurityUtils.secure_compare` for secret comparisons.
- Avoid `params.permit!` and `to_unsafe_h` except for explicitly justified external webhook payloads.
- Avoid raw SQL string interpolation.
- New POST/DELETE endpoints that can trigger paid or sensitive work should be covered by throttling.
- Do not add new plaintext secret/token columns without calling out the risk.

## AI Classifier Rules

- `AiClassifierService::LOCAL_RULES` must contain only terms that are abusive in essentially every context.
- Casual/contextual Hinglish words such as `bakwaas`, `pagal`, `bekar`, `saala`, `bevkoof`, `ullu`, `nikamma`, `kamina`, `harami`, `idiot`, `stupid`, `boring`, and `loser` should not be added to `LOCAL_RULES`.
- If a normal non-abusive sentence can use the word, route it through the AI prompt instead of local keyword matching.
- For Groq prompt fixes, add clarifying examples instead of one-off hardcoded rules.
- Keep star-masking and obfuscation normalization inside `analyze_locally`.

## MCP And VS Code

- The VS Code filesystem MCP server should be scoped to this project only: `/Users/adarshkumar/Desktop/modera-api`.
- Use filesystem MCP for reading and editing project files, not for secrets.
- If MCP prompts for trust or allow, approve only this project-scoped server.

