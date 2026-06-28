# API Contracts — modera-api

Convention for every endpoint's request/response shape. Keep new endpoints
consistent with these.

## Auth

All endpoints except `/api/v1/login`, `/api/v1/signup`,
`/telegram/webhook`, and `/api/v1/webhooks/*` require:
```
Authorization: Bearer <jwt>
```

## Success response shape

Single resource:
```json
{ "id": 1, "name": "...", ... }
```

Collection (paginated):
```json
{
  "videos": [...],
  "next_page_token": "abc123" | null
}
```
or for cursor-based (Instagram):
```json
{
  "posts": [...],
  "next_cursor": "xyz789" | null
}
```
`next_page_token`/`next_cursor` is `null` (not omitted) when there are no
more pages — frontend relies on this to hide "Load More".

Action confirmation (no data to return):
```json
{ "message": "YouTube disconnected successfully" }
```

## Error response shape

```json
{ "error": "Human-readable message", "code": "machine_readable_code" }
```

`code` is REQUIRED whenever the error needs special frontend handling (e.g.
`youtube_reconnect_required`, `instagram_not_connected`, `rate_limited`).
Omit `code` for generic validation errors the frontend just displays as-is.

Multiple validation errors (e.g. model validation failures):
```json
{ "errors": ["Email is invalid", "Password is too short"] }
```
(plural `errors`, array — distinct from singular `error` + `code` above)

## Status codes

| Situation | Status |
|---|---|
| Success, resource returned | 200 |
| Success, resource created | 201 |
| Real JWT invalid/expired/missing | **401** (and ONLY this case) |
| Platform token expired/not connected/quota/validation | **422** |
| Resource not found | 404 |
| Rate limited (rack-attack) | 429 |
| Unexpected server error | 500 (generic message, log the real one) |

## Comment analysis endpoint contract

`POST /api/v1/comments/analyze`
```json
// request
{ "comments": ["text1", "text2"], "platform": "youtube", "video_id": "abc" }
// max 50 comments per request — frontend must chunk larger arrays

// response
{
  "results": [
    { "comment_id": 1, "text": "...", "label": "safe", "confidence": 0.9, "reason": "...", "language": "hinglish" }
  ],
  "usage": { "used": 12, "limit": 500, "resets_at": "2026-07-01", "plan": "starter" }
}
```

## Disconnect endpoints

`DELETE /api/v1/youtube/disconnect`, `DELETE /api/v1/instagram/disconnect`
→ `{ "message": "..." }`, clears stored tokens, never errors if already
disconnected (idempotent).
