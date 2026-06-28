Run a full review of recently changed files using the code-reviewer and
security-auditor sub-agents, in that order. Summarize both reports together
at the end, deduplicating any overlapping findings (e.g. a 401-status issue
that both agents would otherwise both flag separately).

If no files have changed recently, ask which files/directory to review
instead of guessing.
