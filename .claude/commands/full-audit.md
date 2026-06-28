Run a complete audit of the current codebase using all three specialist agents
in sequence. Combine their findings into a single prioritized report.

## Step 1 — Code Review (code-reviewer agent)
Use the code-reviewer agent to review all recently changed files. Focus on:
- N+1 queries
- 401 vs 422 status code misuse
- Transactions wrapping external HTTP calls
- Error message leakage
- Missing indexes
- Fat controllers / duplicated logic

## Step 2 — Security Audit (security-auditor agent)
Use the security-auditor agent immediately after. Focus on:
- Hardcoded secrets in committed files
- Webhook signature verification (Razorpay, Telegram)
- Rate limiting gaps on new endpoints
- CORS / origin checks
- Mass assignment risks

## Step 3 — AI Classifier Check (ai-classifier-tuner agent)
Use the ai-classifier-tuner agent to verify:
- No casual Hinglish words accidentally in LOCAL_RULES
- SYSTEM_PROMPT examples are still consistent
- Star-masking / obfuscation handling is intact
- No new label categories added outside valid_labels list

## Final Output Format

Combine all three reports into ONE summary:

### 🔴 Critical / Blocking
(from any agent — fix before pushing)

### 🟡 Should Fix
(important but not blocking)

### 🟢 Nits / Low Priority
(style, minor improvements)

---
Deduplicate overlapping findings (e.g. a 401 issue flagged by both
code-reviewer and security-auditor should appear only once).

If no issues found in any category, say so clearly — don't pad the report.
