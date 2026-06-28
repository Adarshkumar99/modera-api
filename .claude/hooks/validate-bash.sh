#!/bin/bash
# validate-bash.sh — runs before any bash command Claude Code executes in
# this repo. Blocks a few known-dangerous patterns specific to modera-api.
#
# Claude Code passes the proposed command as $1 (or via stdin depending on
# hook config — adjust invocation in settings.json to match your version).

CMD="$1"

# Block accidental .env exposure
if echo "$CMD" | grep -qE '\bcat\s+\.env\b|\becho\s+.*>\s*\.env\b'; then
  echo "BLOCKED: command touches .env directly. If you need to check a var exists, use 'grep -c KEY_NAME .env' instead of printing values." >&2
  exit 1
fi

# Block git add . / git add -A without a prior status check in the same command
# (cheap guard against accidentally staging .env if gitignore is ever wrong)
if echo "$CMD" | grep -qE '\bgit add (\.|-A|--all)\b' && ! echo "$CMD" | grep -q 'git status'; then
  echo "WARNING: 'git add .' detected. Run 'git status' first to confirm .env is not staged before committing." >&2
  # warn only, don't block — exit 0
fi

# Block destructive DB commands without explicit confirmation phrase
if echo "$CMD" | grep -qE 'db:drop|db:reset' && ! echo "$CMD" | grep -q 'CONFIRM_DROP'; then
  echo "BLOCKED: destructive DB command (db:drop/db:reset) requires the operator to type it manually, not run via automated hook. Ask the user to run this themselves." >&2
  exit 1
fi

exit 0
