#!/usr/bin/env bash
# workflow-worktree.sh — one git worktree per issue, and cleanup once its PR has merged.
# Managed by dev-kit (workflow pack); `kit update` replaces this file.
#
#   workflow-worktree.sh create <issue>-<slug> [type]   branch <type>/<issue>-<slug> from fresh origin/<default>
#                                                        in ../<project-slug>-<issue>-<slug>
#   workflow-worktree.sh sync [--apply]                  remove merged, clean worktrees (dry run by default)
#
# `create` runs scripts/kit/worktree-post-create.sh inside the new worktree when the project has one
# (install dependencies, copy local env files, generate code, …).
#
# `sync` judges merge state ONLY from the branch's newest PR (`gh pr list --head <branch> --state all`).
# Squash merges leave the branch "unmerged" in git's eyes, so `git branch -d` and
# `git merge-base --is-ancestor` would report merged work as unmerged — never use them for this.
# A worktree is removed only when ALL hold:
#   1. it is a sibling ../<project-slug>-* directory of the main checkout (the `create` convention);
#   2. its branch's newest PR is MERGED;
#   3. `git status --porcelain` is empty;
#   4. local HEAD equals the merged PR's head commit (anything beyond it is unshipped work).
# Everything else is reported and left alone. Without an authenticated `gh` it only reports.
set -euo pipefail

# Arrays and string operations below need bash 4; macOS ships 3.2, where they fail with a syntax error.
if ((BASH_VERSINFO[0] < 4)); then
  echo "❌ $(basename "$0") needs bash 4+ (macOS ships 3.2): brew install bash" >&2; exit 1
fi

TYPES="feature fix docs refactor chore enhancement test"

die()  { printf '❌ %s\n' "$*" >&2; exit 1; }
warn() { printf '⚠️  %s\n' "$*" >&2; }
usage() { sed -n '2,8p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

command -v git >/dev/null 2>&1 || die "git is required"
command -v jq  >/dev/null 2>&1 || die "jq is required"

# The main checkout is always the first entry of `git worktree list`, wherever this runs from.
MAIN="$(git worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p' | head -n 1)"
[[ -n "$MAIN" ]] || die "not inside a git repository"
KIT_JSON="$MAIN/.kit/kit.json"
kitvar() { [[ -f "$KIT_JSON" ]] && jq -r --arg k "$1" '.vars[$k] // empty' "$KIT_JSON" || true; }
SLUG="$(kitvar PROJECT_SLUG)"; SLUG="${SLUG:-$(basename "$MAIN")}"
DEFAULT_BRANCH="$(kitvar DEFAULT_BRANCH)"; DEFAULT_BRANCH="${DEFAULT_BRANCH:-main}"
REPO="$(kitvar GITHUB_REPO)"
PARENT="$(dirname "$MAIN")"
PREFIX="$PARENT/$SLUG-"

# ---------------------------------------------------------------- create
cmd_create() {
  local name="${1:-}" type="${2:-}"
  type="${type:-feature}"
  if [[ ! "$name" =~ ^[0-9]+-[a-z0-9][a-z0-9-]*$ ]]; then
    die "name must be <issue>-<slug> with the issue number first, e.g. 42-csv-export (got '${name}').
   No issue yet? Create one first: /new-issue <title> — <type> — <description>"
  fi
  [[ " $TYPES " == *" $type "* ]] || die "type must be one of: $TYPES (got '$type')"

  local branch="$type/$name" dir="$PREFIX$name" base
  [[ ! -e "$dir" ]] || die "$dir already exists — reuse it (cd $dir) instead of creating a second worktree"
  if git -C "$MAIN" show-ref --verify --quiet "refs/heads/$branch"; then
    die "branch $branch already exists locally — attach it with: git worktree add $dir $branch"
  fi
  local other
  other="$(git -C "$MAIN" for-each-ref --format='%(refname:short)' "refs/heads/*/${name%%-*}-*" | head -n 1)"
  [[ -z "$other" ]] || warn "issue ${name%%-*} already has branch '$other' — one issue, one branch"

  if git -C "$MAIN" remote get-url origin >/dev/null 2>&1; then
    echo "→ Fetching origin/$DEFAULT_BRANCH"
    git -C "$MAIN" fetch --quiet origin "$DEFAULT_BRANCH" || die "git fetch origin $DEFAULT_BRANCH failed"
    base="origin/$DEFAULT_BRANCH"
  else
    warn "no 'origin' remote — branching from the local $DEFAULT_BRANCH"
    base="$DEFAULT_BRANCH"
  fi

  echo "🌳 Creating $dir on $branch (from $base @ $(git -C "$MAIN" rev-parse --short "$base"))"
  # --no-track: the branch is pushed to its own name later (git push -u origin HEAD).
  git -C "$MAIN" worktree add --no-track -b "$branch" "$dir" "$base"

  local hook="$dir/scripts/kit/worktree-post-create.sh"
  if [[ -f "$hook" ]]; then
    echo "→ Running scripts/kit/worktree-post-create.sh"
    (cd "$dir" && MAIN_CHECKOUT="$MAIN" bash "$hook") || die "post-create hook failed — the worktree exists at $dir; fix and re-run the hook"
  fi

  echo ""
  echo "✅ Worktree ready for issue #${name%%-*}"
  echo "   cd $dir"
  echo "   # implement, then: make check && git commit … && git push -u origin HEAD"
}

# ---------------------------------------------------------------- sync
newest_pr() { # newest_pr <branch> — JSON {number,state,headRefOid} or null
  # shellcheck disable=SC2054 # the commas belong to the --json field list
  local args=(pr list --head "$1" --state all --limit 1 --json number,state,headRefOid)
  [[ -n "$REPO" ]] && args+=(--repo "$REPO")
  gh "${args[@]}" | jq -c 'first'
}

cmd_sync() {
  local apply=0
  case "${1:-}" in --apply) apply=1 ;; "") ;; *) die "usage: workflow-worktree.sh sync [--apply]" ;; esac

  local gh_ok=1
  if ! command -v gh >/dev/null 2>&1 || ! gh auth status >/dev/null 2>&1; then
    gh_ok=0
    warn "gh is unavailable or unauthenticated — PR state is unknowable, nothing will be removed"
  fi
  if [[ $apply == 1 ]]; then echo "Worktree sync — APPLYING removals"
  else echo "Worktree sync — DRY RUN (pass --apply to remove)"; fi
  echo ""

  local here; here="$(pwd -P)"
  local removable=0 removed=0 failed=0
  local path="" branch=""
  # Parse `git worktree list --porcelain` into "path<TAB>branch" (branch empty when detached).
  while IFS=$'\t' read -r path branch; do
    [[ "$path" == "$MAIN" ]] && continue
    [[ "$path" == "$PREFIX"* ]] || continue          # not ours (other tools' worktrees are never touched)
    local label; label="$(basename "$path")  [${branch:-detached}]"
    local reason="" action="keep"

    if [[ -z "$branch" ]]; then
      reason="detached HEAD"
    elif [[ ! -d "$path" ]]; then
      reason="directory missing — run: git worktree prune"
    elif [[ -n "$(git -C "$path" status --porcelain)" ]]; then
      reason="$(git -C "$path" status --porcelain | wc -l | tr -d ' ') uncommitted/untracked file(s)"
    elif [[ $gh_ok == 0 ]]; then
      reason="PR state unknown (gh unavailable)"
    else
      local pr state number head_oid local_head
      if ! pr="$(newest_pr "$branch")"; then
        failed=$((failed + 1)); echo "  ✗ $label — could not query PRs" >&2; continue
      fi
      if [[ "$pr" == "null" ]]; then
        reason="no PR for this branch"
      else
        state="$(jq -r .state <<<"$pr")"; number="$(jq -r .number <<<"$pr")"; head_oid="$(jq -r .headRefOid <<<"$pr")"
        local_head="$(git -C "$path" rev-parse HEAD)"
        case "$state" in
          OPEN)   reason="PR #$number still open" ;;
          MERGED) if [[ "$local_head" == "$head_oid" ]]; then action="remove"; reason="PR #$number merged, tree clean"
                  else reason="local commits beyond merged PR #$number — unshipped work"; fi ;;
          *)      reason="PR #$number closed without merging — needs a human decision" ;;
        esac
      fi
    fi
    if [[ "$action" == "remove" && ( "$here" == "$path" || "$here" == "$path"/* ) ]]; then
      action="keep"; reason="$reason — but this shell is inside it; run from the main checkout"
    fi

    if [[ "$action" == "keep" ]]; then
      echo "  · keep    $label — $reason"
      continue
    fi
    removable=$((removable + 1))
    if [[ $apply == 0 ]]; then
      echo "  ✓ remove  $label — $reason"
      continue
    fi
    # No --force anywhere: if git refuses, the worktree is kept and reported.
    if git -C "$MAIN" worktree remove "$path" 2>"${TMPDIR:-/tmp}/wt-sync.err"; then
      # -D, not -d: after a squash merge git still sees the branch as unmerged; rule 4 proved it shipped.
      git -C "$MAIN" branch -D "$branch" >/dev/null 2>&1 || warn "worktree removed but branch $branch could not be deleted"
      removed=$((removed + 1)); echo "  ✓ removed $label — $reason"
    else
      failed=$((failed + 1)); echo "  ✗ $label — removal failed: $(head -n 1 "${TMPDIR:-/tmp}/wt-sync.err")" >&2
    fi
  done < <(git -C "$MAIN" worktree list --porcelain | awk '
      /^worktree / { if (p != "") print p "\t" b; p = substr($0, 10); b = "" }
      /^branch /   { b = substr($0, 8); sub(/^refs\/heads\//, "", b) }
      END          { if (p != "") print p "\t" b }')

  [[ $apply == 1 ]] && git -C "$MAIN" worktree prune
  echo ""
  if [[ $apply == 1 ]]; then
    echo "Removed $removed worktree(s)$( ((failed)) && echo ", $failed failure(s)" || true)."
  else
    echo "$removable worktree(s) removable. Re-run with --apply (make worktree-sync-apply) to remove them."
  fi
  ((failed == 0))
}

cmd="${1:-help}"; shift || true
case "$cmd" in
  create) cmd_create "$@" ;;
  sync)   cmd_sync "$@" ;;
  help|-h|--help) usage ;;
  *) usage; exit 1 ;;
esac
