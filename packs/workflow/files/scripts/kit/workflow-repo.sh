#!/usr/bin/env bash
# workflow-repo.sh — the GitHub side of the gates: the repository, its first push and the
# protection of the default branch. Managed by dev-kit (workflow pack); `kit update` replaces this file.
#
#   workflow-repo.sh setup [--apply] [--visibility private|public] [--reviews <n>]
#
# Local hooks stop a direct push to the default branch, but a clone without the hooks (or
# `--no-verify`) skips them. `setup` puts the same rules on the server, where they cannot be skipped:
#   1. the repository exists (created private unless --visibility public);
#   2. `origin` points at it;
#   3. the default branch is on the remote (the bootstrap push the pre-push hook allows once);
#   4. squash is the only merge method (the workflow merges by squash);
#   5. a ruleset on the default branch: changes only by pull request, no force-push, no deletion,
#      and the "CI result" check required when the project has the cicd-actions CI workflow.
#
# It is a dry run unless --apply is given, and it only changes what differs, so it is safe to
# run again. --reviews sets the approvals a pull request needs (default 0, because a person
# working alone cannot approve their own pull request); without it an existing count is kept.
# Rulesets on a private repository need a paid GitHub plan: the script says so and stops there.
#
# Config comes from .kit/kit.json (.vars.GITHUB_REPO, .vars.DEFAULT_BRANCH).
# Needs: gh (authenticated, admin on the repository), jq, git.
set -euo pipefail

# Arrays and string operations below need bash 4; macOS ships 3.2, where they fail with a syntax error.
if ((BASH_VERSINFO[0] < 4)); then
  echo "❌ $(basename "$0") needs bash 4+ (macOS ships 3.2): brew install bash" >&2; exit 1
fi

RULESET_NAME="dev-kit: default branch"
CI_WORKFLOW=".github/workflows/ci.yml"
CI_CHECK="CI result"

die()  { printf '❌ %s\n' "$*" >&2; exit 1; }
warn() { printf '⚠️  %s\n' "$*" >&2; }
need() { command -v "$1" >/dev/null 2>&1 || die "'$1' is required but not installed"; }
usage() { sed -n '2,5p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

cmd="${1:-}"; [[ $# -gt 0 ]] && shift
case "$cmd" in
  setup) ;;
  ""|-h|--help|help) usage; exit 0 ;;
  *) usage >&2; die "unknown command: $cmd" ;;
esac

APPLY=0; VISIBILITY=private; REVIEWS=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --apply) APPLY=1; shift ;;
    --visibility) VISIBILITY="${2:-}"; shift 2 || die "--visibility needs a value" ;;
    --reviews) REVIEWS="${2:-}"; shift 2 || die "--reviews needs a value" ;;
    *) die "unknown option: $1" ;;
  esac
done
[[ "$VISIBILITY" == private || "$VISIBILITY" == public ]] || die "--visibility must be private or public"
[[ -z "$REVIEWS" || "$REVIEWS" =~ ^([0-9]|10)$ ]] || die "--reviews must be a number from 0 to 10"

need jq; need git; need gh
gh auth status >/dev/null 2>&1 || die "gh is not authenticated (gh auth login)"

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git repository"
KIT_JSON="$ROOT/.kit/kit.json"
[[ -f "$KIT_JSON" ]] || die "$KIT_JSON not found — is dev-kit installed here?"
kitvar() { jq -r --arg k "$1" '.vars[$k] // empty' "$KIT_JSON"; }
REPO="$(kitvar GITHUB_REPO)"
[[ "$REPO" == */* ]] || die ".vars.GITHUB_REPO in $KIT_JSON must be owner/repo"
DEFAULT="$(kitvar DEFAULT_BRANCH)"; DEFAULT="${DEFAULT:-main}"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pending=0
have() { printf '✅ %s\n' "$*"; }
todo() { # a change: announced in a dry run, about to happen with --apply
  pending=$((pending + 1))
  if ((APPLY)); then printf '→ %s\n' "$*"; else printf '• would %s\n' "$*"; fi
}

# Reads the repository into $repo_json; leaves it empty when the repository does not exist.
repo_json=""
fetch_repo() {
  if repo_json="$(gh api "repos/$REPO" 2>"$TMP/err")"; then return 0; fi
  repo_json=""
  grep -q 'HTTP 404' "$TMP/err" && return 0
  cat "$TMP/err" >&2
  die "cannot read $REPO"
}

# ---------------------------------------------------------------- 1. repository
fetch_repo
if [[ -n "$repo_json" ]]; then
  have "repository $REPO exists ($(jq -r 'if .private then "private" else "public" end' <<<"$repo_json"))"
else
  todo "create the $VISIBILITY repository $REPO"
  if ((APPLY)); then
    gh repo create "$REPO" "--$VISIBILITY" >/dev/null || die "could not create $REPO"
    fetch_repo
    [[ -n "$repo_json" ]] || die "$REPO was created but cannot be read yet — run again in a moment"
  fi
fi

# ---------------------------------------------------------------- 2. origin
origin="$(git -C "$ROOT" remote get-url origin 2>/dev/null || true)"
if [[ -n "$origin" ]]; then
  have "origin → $origin"
  if [[ -n "$repo_json" ]]; then
    lc_origin="$(tr '[:upper:]' '[:lower:]' <<<"$origin")"
    lc_repo="$(tr '[:upper:]' '[:lower:]' <<<"$REPO")"
    if [[ "$lc_origin" != *"$lc_repo"* && "$origin" != "$(jq -r .clone_url <<<"$repo_json")" ]]; then
      warn "origin does not look like $REPO — check it before pushing (git remote set-url origin …)"
    fi
  fi
else
  todo "add the 'origin' remote for $REPO"
  if ((APPLY)); then
    proto="$(gh config get git_protocol 2>/dev/null || true)"
    if [[ "$proto" == ssh ]]; then origin="$(jq -r .ssh_url <<<"$repo_json")"
    else origin="$(jq -r .clone_url <<<"$repo_json")"; fi
    git -C "$ROOT" remote add origin "$origin"
  fi
fi

# ---------------------------------------------------------------- 3. first push
on_remote=0
if [[ -n "$repo_json" && -n "$origin" ]]; then
  rc=0
  git -C "$ROOT" ls-remote --exit-code --heads origin "$DEFAULT" >/dev/null 2>"$TMP/err" || rc=$?
  case "$rc" in
    0) on_remote=1 ;;
    2) ;; # the remote answered and has no such branch
    *) cat "$TMP/err" >&2; die "cannot reach origin ($origin)" ;;
  esac
fi
if ((on_remote)); then
  have "'$DEFAULT' is on the remote"
elif ! git -C "$ROOT" rev-parse --verify -q "refs/heads/$DEFAULT" >/dev/null; then
  todo "push the first commit of '$DEFAULT' — there is none yet: commit first (git add -A && git commit -m \"chore: initial commit\")"
  if ((APPLY)); then die "nothing to push: '$DEFAULT' has no commit yet. Commit, then run this again."; fi
else
  todo "push '$DEFAULT' to origin (the one direct push the pre-push hook allows)"
  if ((APPLY)); then
    git -C "$ROOT" push -u origin "$DEFAULT" || die "the first push failed — fix the cause above, then run this again"
  fi
fi

# ---------------------------------------------------------------- 4. merge method
if [[ -n "$repo_json" ]] && jq -e '.allow_squash_merge == true and .allow_merge_commit == false and .allow_rebase_merge == false' <<<"$repo_json" >/dev/null; then
  have "squash is the only merge method"
else
  todo "make squash the only merge method"
  if ((APPLY)); then
    jq -n '{allow_squash_merge: true, allow_merge_commit: false, allow_rebase_merge: false}' \
      | gh api -X PATCH "repos/$REPO" --input - >/dev/null \
      || die "could not change the merge settings of $REPO (admin access is needed)"
  fi
fi

# ---------------------------------------------------------------- 5. ruleset
with_ci=false
if [[ -f "$ROOT/$CI_WORKFLOW" ]] && grep -q "name: $CI_CHECK" "$ROOT/$CI_WORKFLOW"; then with_ci=true; fi

plan_hint="rulesets are not available on $REPO: a private repository needs a paid GitHub plan. Make it public or upgrade, then run this again."
ruleset_api() { # ruleset_api <gh api args…> — stdout is the response; explains a plan refusal
  if gh api "$@" 2>"$TMP/err"; then return 0; fi
  if grep -q 'Upgrade to' "$TMP/err"; then die "$plan_hint"; fi
  cat "$TMP/err" >&2
  die "the rulesets API refused the request (admin access on $REPO is needed)"
}

existing=""; ruleset_id=""
if [[ -n "$repo_json" ]]; then
  list="$(ruleset_api "repos/$REPO/rulesets?includes_parents=false")"
  ruleset_id="$(jq -r --arg n "$RULESET_NAME" '[.[] | select(.name == $n)][0].id // empty' <<<"$list")"
  [[ -z "$ruleset_id" ]] || existing="$(ruleset_api "repos/$REPO/rulesets/$ruleset_id")"
fi

# Without --reviews, keep the count an existing ruleset already asks for: never lower it silently.
reviews="$REVIEWS"
if [[ -z "$reviews" && -n "$existing" ]]; then
  reviews="$(jq -r '[.rules[] | select(.type == "pull_request")][0].parameters.required_approving_review_count // empty' <<<"$existing")"
fi
reviews="${reviews:-0}"

desired="$(jq -n --arg name "$RULESET_NAME" --arg check "$CI_CHECK" --argjson reviews "$reviews" --argjson ci "$with_ci" '
  {
    name: $name, target: "branch", enforcement: "active",
    conditions: {ref_name: {include: ["~DEFAULT_BRANCH"], exclude: []}},
    rules: ([
      {type: "deletion"},
      {type: "non_fast_forward"},
      {type: "pull_request", parameters: {
        required_approving_review_count: $reviews,
        dismiss_stale_reviews_on_push: false,
        require_code_owner_review: false,
        require_last_push_approval: false,
        required_review_thread_resolution: false
      }}
    ] + (if $ci then [
      {type: "required_status_checks", parameters: {
        strict_required_status_checks_policy: false,
        required_status_checks: [{context: $check}]
      }}
    ] else [] end))
  }')"

summary="pull request required ($reviews approval(s)), no force-push, no deletion"
if [[ "$with_ci" == true ]]; then summary="$summary, required check \"$CI_CHECK\""
else summary="$summary; no required check ($CI_WORKFLOW from the cicd-actions pack is not here)"; fi

# "In place" = active, on the default branch, with the three rule types, the approval count and
# (when the project has CI) the required check. Anything else in the ruleset — extra rules,
# stricter pull-request settings, more required checks — was added by hand and is not drift.
in_place() {
  jq -n -e --argjson c "$existing" --arg check "$CI_CHECK" --argjson reviews "$reviews" --argjson ci "$with_ci" '
    ($c.rules // []) as $r
    | $c.enforcement == "active"
    and (($c.conditions.ref_name.include // []) | index("~DEFAULT_BRANCH") != null)
    and ([$r[].type] | index("deletion") != null and index("non_fast_forward") != null)
    and ([$r[] | select(.type == "pull_request")][0].parameters.required_approving_review_count == $reviews)
    and (($ci | not) or ([$r[] | select(.type == "required_status_checks")
                          | .parameters.required_status_checks[]?.context] | index($check) != null))' >/dev/null
}

if [[ -n "$existing" ]] && in_place; then
  have "ruleset \"$RULESET_NAME\": $summary"
elif [[ -n "$existing" ]]; then
  todo "update ruleset \"$RULESET_NAME\": $summary"
  if ((APPLY)); then
    # Change only what this script manages: rules of other types, extra parameters, other
    # required checks and bypass actors that somebody added by hand are kept.
    jq -n --argjson c "$existing" --argjson d "$desired" '
      ($c.rules // []) as $old
      | ($d.rules | map(.type)) as $ours
      | [$d.rules[] | . as $r
          | ([$old[] | select(.type == $r.type)][0].parameters // {}) as $op
          | if $r.parameters then
              .parameters = ($r.parameters + $op)
              | if $r.type == "pull_request" then
                  .parameters.required_approving_review_count = $r.parameters.required_approving_review_count
                elif $r.type == "required_status_checks" then
                  .parameters.required_status_checks =
                    ((($op.required_status_checks // []) + $r.parameters.required_status_checks) | unique_by(.context))
                else . end
            else . end] as $mine
      | $d + {rules: ($mine + [$old[] | select(.type as $t | $ours | index($t) | not)]),
              bypass_actors: ($c.bypass_actors // [])}' \
      | ruleset_api -X PUT "repos/$REPO/rulesets/$ruleset_id" --input - >/dev/null
  fi
else
  todo "create ruleset \"$RULESET_NAME\": $summary"
  if ((APPLY)); then
    ruleset_api -X POST "repos/$REPO/rulesets" --input - <<<"$desired" >/dev/null
  fi
fi

# ---------------------------------------------------------------- result
echo ""
if ((pending == 0)); then
  echo "Nothing to do: $REPO is set up."
elif ((APPLY)); then
  echo "Done: $pending change(s) applied to $REPO."
else
  echo "Dry run: $pending change(s). Apply with: make repo-setup apply=1"
fi
