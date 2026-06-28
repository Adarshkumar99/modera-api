# Testing & QA — modera-api

## Manual testing checklist (no automated test suite yet — known gap)

When changing any of these, manually verify before considering done:

### Auth / session
- [ ] Login with correct credentials works
- [ ] Login with wrong credentials shows generic error (not "email exists
      but wrong password" — don't leak which field was wrong)
- [ ] A genuinely expired/invalid JWT triggers logout + redirect to `/login`
- [ ] A platform-specific 422 (e.g. YouTube reconnect needed) does
      **NOT** trigger logout — this is the #1 regression to watch for

### Comment analysis
- [ ] Pasting Hinglish casual criticism ("bakwaas", "pagal", "bekar") comes
      back `safe`, not `toxic` — this regresses easily if LOCAL_RULES or the
      Groq prompt is touched
- [ ] Actual gaaliyan (madarchod, chutiya, etc.) come back `toxic`
- [ ] Star-masked gaaliyan (`ch**iya`) still match
- [ ] Submitting >50 comments in one manual batch is rejected or chunked,
      never silently drops comments past #50

### Pagination
- [ ] YouTube/Instagram "Load More" button disappears when no more pages
      (`next_page_token`/`next_cursor` is `null`)
- [ ] Loading more comments appends, doesn't replace, existing list
- [ ] Newly-loaded comments get analyzed; previously-analyzed ones aren't
      re-sent to the AI (cost control)

### Background jobs
- [ ] Re-running a moderation job on the same user/video doesn't create
      duplicate `Comment` rows for already-seen comments
- [ ] A revoked/expired YouTube refresh token sets
      `youtube_connection_status: "needs_reconnect"` instead of crashing
      the job loop

### Billing
- [ ] Razorpay webhook signature is verified before processing — test with
      a tampered payload, confirm it's rejected
- [ ] Subscription status updates correctly map to `User#plan` and
      `User#monthly_limit`

### Security regression checks (run security-auditor agent before each push)
- [ ] No new hardcoded secrets in committed files
- [ ] No new endpoint introduces a 401 for non-session reasons
- [ ] Any new POST/DELETE endpoint that hits a paid external API has a
      rack-attack throttle

## When adding a new migration

- [ ] Index any column used in `find_by`/`where` in a hot path (webhook,
      OAuth callback, job loop) — check existing `db/schema.rb` indexes for
      the pattern to follow
- [ ] Run `bin/rails db:migrate` locally and confirm `db/schema.rb` updated
      cleanly before committing
