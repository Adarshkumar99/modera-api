Given a description of a bug or a misclassified comment, fix the issue end
to end:

1. Reproduce/locate the exact code path causing it (don't guess — read the
   relevant controller/service/job first).
2. If it's an AI classification issue, use the ai-classifier-tuner agent's
   approach: check whether the fix belongs in LOCAL_RULES or the Groq
   SYSTEM_PROMPT (see `.claude/agents/ai-classifier-tuner.md` for the
   decision rule).
3. If it's a 401-vs-422 issue, check every other endpoint in the same
   controller for the same mistake, not just the one reported.
4. After fixing, list which manual QA checklist items (see
   `.claude/rules/testing-qa.md`) are relevant to re-verify, and actually
   walk through them if you have the ability to run the app.
5. Note in your summary whether `bin/rails db:migrate` or a server restart
   is needed for the fix to take effect — don't assume the user knows.

Ask for the bug description / steps to reproduce if not already provided.
