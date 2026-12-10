#!/usr/bin/env bash
# db-safety guard — GitHub Copilot preToolUse hook, managed by dev-kit (db-safety pack).
#
# The Copilot twin of .claude/hooks/db-safety-guard.mjs. It runs the SAME rules (and the
# project's .claude/db-safety.json extension) by invoking that script, so both AI tools
# make identical deny / ask / allow decisions.
#
# Input (stdin):  Copilot hook JSON, e.g. {"toolName":"bash","toolArgs":"{\"command\":\"…\"}"}
# Output (stdout): {"permissionDecision":"deny|ask","permissionDecisionReason":"…"} or nothing (allow)
#
# Environment:
#   DB_SAFETY_ASK_AS_DENY=true  turn "ask" into "deny" (for hosts that cannot prompt)
#
# Without Node the guard fails closed: any input mentioning an irreversible form is denied.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
guard="$root/.claude/hooks/db-safety-guard.mjs"
input="$(cat)"

if command -v node >/dev/null 2>&1 && [[ -f "$guard" ]]; then
  printf '%s' "$input" | CLAUDE_PROJECT_DIR="$root" node "$guard" --format=copilot
  exit 0
fi

# Fallback: coarse scan of the raw payload for the irreversible forms.
deny_re='prisma[[:space:]]+db[[:space:]]+push.*--(accept-data-loss|force-reset)|prisma[[:space:]]+migrate[[:space:]]+reset|(^|[^[:alnum:]_-])dropdb[[:space:]]|DROP[[:space:]]+(DATABASE|SCHEMA|TABLE)|TRUNCATE|db:(drop|reset|purge|schema:load)|manage\.py[[:space:]]+(flush|reset_db)|downgrade[[:space:]]+base|migrate:rollback.*--all|schema:drop|drizzle-kit[[:space:]]+drop|supabase[[:space:]]+db[[:space:]]+reset|FLUSH(ALL|DB)'
# A here-string, not a pipe: under pipefail a pipe into `grep -q` can report failure on a match,
# and a lost match here would let the command through.
if grep -qiE "$deny_re" <<<"$input"; then
  printf '%s\n' '{"permissionDecision":"deny","permissionDecisionReason":"[db-safety] Node is not available to analyse this command and it mentions an irreversible database operation. Ask the user to run it themselves."}'
fi
exit 0
