#!/usr/bin/env bash
# GraphQL queries are single-quoted on purpose: $vars are GraphQL variables, not shell.
# shellcheck disable=SC2016
# workflow-board.sh — the GitHub Project (v2) board that carries the issue lifecycle.
# Managed by dev-kit (workflow pack); `kit update` replaces this file.
#
#   workflow-board.sh setup [--force]                  create/verify the board, Status options, labels
#   workflow-board.sh status <issue>                   print the issue's current board status
#   workflow-board.sh set-status <issue> "<Status>" [--decided]
#                                                      move the card (adds the issue to the board if needed);
#                                                      --decided is required to move a card OUT of Design
#   workflow-board.sh sync [--apply]                   closed issues → Manual QA; parents follow children
#
# Config comes from .kit/kit.json at run time (.vars.GITHUB_REPO, .vars.GITHUB_OWNER,
# .vars.BOARD_NUMBER, .vars.PROJECT_NAME). Project, field and option IDs are always resolved
# BY NAME through the GraphQL API — never hardcoded — so the same script works on any board,
# user- or organisation-owned.
#
# Rules this script enforces:
#   - It never sets `Done` on its own: only a human does (`set-status <n> Done --human`).
#   - `Design` is an owner gate: a card moves INTO it freely, but OUT of it only with `--decided`,
#     i.e. after the owner's pick is recorded on the issue. `sync` never moves a card out of Design.
#   - `sync` moves closed-as-completed issues to `Manual QA` and only REPORTS issues closed as
#     not planned / duplicate — "Manual QA" would claim there is something to verify.
#   - A parent (GitHub sub-issues or `- [ ] #N` task-list lines in its body; nothing else) moves to
#     `Manual QA` once every child is closed as completed or already at Manual QA / Done.
#   - `sync` is a dry run unless --apply is given. Cards in `Design` are reported, never moved.
#
# Needs: gh (authenticated, with the `project` scope: gh auth refresh -s project), jq, git.
set -euo pipefail

# Arrays and string operations below need bash 4; macOS ships 3.2, where they fail with a syntax error.
if ((BASH_VERSINFO[0] < 4)); then
  echo "❌ $(basename "$0") needs bash 4+ (macOS ships 3.2): brew install bash" >&2; exit 1
fi

LIFECYCLE=("Backlog" "Refinement" "Design" "Arch Review" "QA Scenarios" "Ready for Dev" "In Progress" "QA in Progress" "Manual QA" "Done")
LIFECYCLE_DESC=(
  "Captured, not yet triaged into work"
  "Business analyst + product owner write the spec and stories"
  "UI designer proposes mockups (needs-design); waits for the owner's pick"
  "Solutions architect reviews the design"
  "Test scenarios written for every acceptance criterion"
  "Refined and approved; a developer can start"
  "Being implemented in its worktree"
  "PR open: review, CI and scenario verification"
  "Merged; a human verifies the change"
  "Verified by a human (only a human sets this)"
)
LIFECYCLE_COLOR=(GRAY PURPLE RED PURPLE PINK BLUE YELLOW ORANGE GREEN GREEN)
TARGET_STATUS="Manual QA"
GATE_STATUS="Design"   # owner gate: never left without --decided, never touched by sync

die()  { printf '❌ %s\n' "$*" >&2; exit 1; }
warn() { printf '⚠️  %s\n' "$*" >&2; }
need() { command -v "$1" >/dev/null 2>&1 || die "'$1' is required but not installed"; }

usage() { sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

need jq; need git; need gh

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git repository"
KIT_JSON="$ROOT/.kit/kit.json"
[[ -f "$KIT_JSON" ]] || die "$KIT_JSON not found — is dev-kit installed here?"

kitvar() { jq -r --arg k "$1" '.vars[$k] // empty' "$KIT_JSON"; }
REPO="$(kitvar GITHUB_REPO)"
[[ "$REPO" == */* ]] || die ".vars.GITHUB_REPO in $KIT_JSON must be owner/repo"
OWNER="$(kitvar GITHUB_OWNER)"; OWNER="${OWNER:-${REPO%%/*}}"
REPO_NAME="${REPO#*/}"
BOARD="$(kitvar BOARD_NUMBER)"
PROJECT_NAME="$(kitvar PROJECT_NAME)"; PROJECT_NAME="${PROJECT_NAME:-$REPO_NAME}"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# ---------------------------------------------------------------- GraphQL helper
# gql <query> [variables-json] — prints the response; non-zero (message on stderr) on any error.
gql() {
  local q="$1" vars="${2:-}" out
  [[ -n "$vars" ]] || vars='{}'
  if ! out="$(jq -n --arg q "$q" --argjson v "$vars" '{query: $q, variables: $v}' \
               | gh api graphql --input - 2>"$TMP/gql.err")"; then
    if jq -e '.errors' >/dev/null 2>&1 <<<"$out"; then jq -r '.errors[].message' <<<"$out" >&2
    else cat "$TMP/gql.err" >&2; fi
    return 1
  fi
  if jq -e '(.errors // []) | length > 0' >/dev/null <<<"$out"; then
    jq -r '.errors[].message' <<<"$out" >&2
    return 1
  fi
  printf '%s' "$out"
}

is_lifecycle_status() {
  local s
  for s in "${LIFECYCLE[@]}"; do [[ "$s" == "$1" ]] && return 0; done
  return 1
}

# ---------------------------------------------------------------- project resolution
PROJECT_ID="" PROJECT_URL="" STATUS_FIELD_ID="" OPTIONS_JSON="[]"

Q_PROJECT='
query($owner: String!, $number: Int!) {
  repositoryOwner(login: $owner) {
    __typename
    ... on ProjectV2Owner {
      projectV2(number: $number) {
        id title url
        items(first: 1) { totalCount }
        field(name: "Status") {
          __typename
          ... on ProjectV2SingleSelectField { id options { id name color description } }
        }
      }
    }
  }
}'

require_board() {
  [[ -n "$BOARD" ]] || die "no board configured (.vars.BOARD_NUMBER is empty) — run: make board-setup"
}

load_project() {
  require_board
  local out
  out="$(gql "$Q_PROJECT" "$(jq -n --arg o "$OWNER" --argjson n "$BOARD" '{owner: $o, number: $n}')")" \
    || die "cannot read project #$BOARD of $OWNER (gh needs the 'project' scope: gh auth refresh -s project)"
  PROJECT_JSON="$(jq -c '.data.repositoryOwner.projectV2' <<<"$out")"
  [[ "$PROJECT_JSON" != "null" ]] || die "project #$BOARD not found for owner $OWNER"
  PROJECT_ID="$(jq -r '.id' <<<"$PROJECT_JSON")"
  PROJECT_URL="$(jq -r '.url' <<<"$PROJECT_JSON")"
  STATUS_FIELD_ID="$(jq -r '.field.id // empty' <<<"$PROJECT_JSON")"
  OPTIONS_JSON="$(jq -c '.field.options // []' <<<"$PROJECT_JSON")"
}

option_id() { jq -r --arg n "$1" '.[] | select(.name == $n) | .id' <<<"$OPTIONS_JSON"; }

require_status_option() { # require_status_option <name> — prints the option id
  [[ -n "$STATUS_FIELD_ID" ]] || die "project #$BOARD has no single-select 'Status' field — run: make board-setup"
  local id; id="$(option_id "$1")"
  [[ -n "$id" ]] || die "project #$BOARD has no '$1' status (has: $(jq -r 'map(.name) | join(", ")' <<<"$OPTIONS_JSON")) — run: make board-setup"
  printf '%s' "$id"
}

M_SET_STATUS='
mutation($project: ID!, $item: ID!, $field: ID!, $option: String!) {
  updateProjectV2ItemFieldValue(input: {projectId: $project, itemId: $item, fieldId: $field,
                                        value: {singleSelectOptionId: $option}}) {
    projectV2Item { id }
  }
}'

set_item_status() { # set_item_status <item-id> <option-id>
  gql "$M_SET_STATUS" "$(jq -n --arg p "$PROJECT_ID" --arg i "$1" --arg f "$STATUS_FIELD_ID" --arg o "$2" \
    '{project: $p, item: $i, field: $f, option: $o}')" >/dev/null
}

# ---------------------------------------------------------------- setup
lifecycle_options_json() {
  local i
  for i in "${!LIFECYCLE[@]}"; do
    jq -n --arg n "${LIFECYCLE[$i]}" --arg d "${LIFECYCLE_DESC[$i]}" --arg c "${LIFECYCLE_COLOR[$i]}" \
      '{name: $n, description: $d, color: $c}'
  done | jq -s -c .
}

# Does the API accept `id` on a single-select option input? If so, passing the existing ids back
# keeps those options (and every card's value) while new options are added. Checked by
# introspection, never assumed.
option_ids_supported() {
  local out
  out="$(gql 'query { __type(name: "ProjectV2SingleSelectFieldOptionInput") { inputFields { name } } }')" || return 1
  jq -e '(.data.__type.inputFields // []) | map(.name) | index("id") != null' >/dev/null <<<"$out"
}

# The lifecycle options with every existing option's id, name, colour and description kept as-is.
merged_options_json() {
  local i
  for i in "${!LIFECYCLE[@]}"; do
    jq -n -c --arg n "${LIFECYCLE[$i]}" --arg d "${LIFECYCLE_DESC[$i]}" --arg c "${LIFECYCLE_COLOR[$i]}" \
      --argjson cur "$OPTIONS_JSON" '
      ($cur | map(select(.name == $n)) | first) as $o
      | if $o == null then {name: $n, description: $d, color: $c}
        else {id: $o.id, name: $o.name, description: ($o.description // ""), color: ($o.color // $c)} end'
  done | jq -s -c .
}

M_UPDATE_OPTIONS='mutation($f: ID!, $opts: [ProjectV2SingleSelectFieldOptionInput!]!) {
  updateProjectV2Field(input: {fieldId: $f, singleSelectOptions: $opts}) {
    projectV2Field { ... on ProjectV2SingleSelectField { id } }
  }
}'

cmd_setup() {
  local force=0
  [[ "${1:-}" == "--force" ]] && force=1

  if [[ -z "$BOARD" ]]; then
    echo "→ Creating GitHub Project \"$PROJECT_NAME\" for $OWNER"
    local created
    created="$(gh project create --owner "$OWNER" --title "$PROJECT_NAME" --format json)" \
      || die "gh project create failed (gh needs the 'project' scope: gh auth refresh -s project)"
    BOARD="$(jq -r '.number' <<<"$created")"
    [[ "$BOARD" =~ ^[0-9]+$ ]] || die "could not read the new project number from: $created"
    jq --arg n "$BOARD" '.vars.BOARD_NUMBER = $n' "$KIT_JSON" > "$KIT_JSON.tmp" && mv "$KIT_JSON.tmp" "$KIT_JSON"
    echo "✅ Project #$BOARD created; BOARD_NUMBER written to .kit/kit.json (commit it)"
    if gh project link "$BOARD" --owner "$OWNER" --repo "$REPO" >/dev/null 2>&1; then
      echo "✅ Project linked to $REPO"
    else
      warn "could not link the project to $REPO — link it in the project's settings if you want it listed there"
    fi
  else
    echo "→ Using project #$BOARD of $OWNER"
  fi

  load_project
  local wanted current
  wanted="$(printf '%s\n' "${LIFECYCLE[@]}" | jq -R . | jq -s -c .)"
  current="$(jq -c 'map(.name)' <<<"$OPTIONS_JSON")"

  if [[ -z "$STATUS_FIELD_ID" ]]; then
    echo "→ Creating the Status field with the ${#LIFECYCLE[@]} lifecycle options"
    gql 'mutation($p: ID!, $opts: [ProjectV2SingleSelectFieldOptionInput!]!) {
           createProjectV2Field(input: {projectId: $p, dataType: SINGLE_SELECT, name: "Status", singleSelectOptions: $opts}) {
             projectV2Field { ... on ProjectV2SingleSelectField { id } }
           }
         }' "$(jq -n --arg p "$PROJECT_ID" --argjson o "$(lifecycle_options_json)" '{p: $p, opts: $o}')" >/dev/null \
      || die "could not create the Status field — add it by hand with options: ${LIFECYCLE[*]}"
  elif [[ "$current" == "$wanted" ]]; then
    echo "✅ Status options match the lifecycle"
  else
    local items missing additive
    items="$(jq -r '.items.totalCount' <<<"$PROJECT_JSON")"
    missing="$(jq -n -r --argjson c "$current" --argjson w "$wanted" '$w - $c | join(", ")')"
    # Additive = every existing option is a lifecycle option, already in lifecycle order; only
    # some are missing (e.g. a board created before the Design stage existed).
    additive="$(jq -n -r --argjson c "$current" --argjson w "$wanted" \
      '(($c - $w) | length == 0) and ([$w[] | select(. as $x | $c | index($x))] == $c)')"
    echo "Status options are:    $(jq -r 'join(" · ")' <<<"$current")"
    echo "Lifecycle needs:       $(jq -r 'join(" · ")' <<<"$wanted")"
    if [[ "$items" != 0 && $force -eq 0 ]]; then
      if [[ "$additive" == "true" ]] && option_ids_supported; then
        echo "→ Adding the missing option(s) ($missing), passing every existing option id back so cards keep their status"
        local before; before="$(jq -c 'map({(.name): .id}) | add // {}' <<<"$OPTIONS_JSON")"
        gql "$M_UPDATE_OPTIONS" "$(jq -n --arg f "$STATUS_FIELD_ID" --argjson o "$(merged_options_json)" '{f: $f, opts: $o}')" >/dev/null \
          || die "could not add $missing — add it by hand in the project's Status field settings, in lifecycle order: ${LIFECYCLE[*]}"
        load_project
        local changed
        changed="$(jq -r --argjson b "$before" '[.[] | select($b[.name] != null and $b[.name] != .id) | .name] | join(", ")' <<<"$OPTIONS_JSON")"
        if [[ -n "$changed" ]]; then
          warn "the API re-created option(s) $changed — cards that had them may have lost their status; check the board"
        else
          echo "✅ Existing option ids preserved"
        fi
      else
        warn "the board already has $items item(s); replacing the Status options can clear their status."
        if [[ "$additive" == "true" ]]; then
          warn "Only $missing is missing. Add it by hand in the project's Status field settings (the web UI"
          warn "adds an option without touching existing cards), in lifecycle order: ${LIFECYCLE[*]}"
        else
          warn "Edit the options by hand in the project's Status field settings, or re-run: make board-setup force=1"
        fi
        exit 1
      fi
    else
      echo "→ Replacing the Status options with the ${#LIFECYCLE[@]} lifecycle options"
      gql "$M_UPDATE_OPTIONS" "$(jq -n --arg f "$STATUS_FIELD_ID" --argjson o "$(lifecycle_options_json)" '{f: $f, opts: $o}')" >/dev/null \
        || die "could not update the Status options — set them by hand, in this order: ${LIFECYCLE[*]}"
    fi
  fi
  load_project
  if [[ "$(jq -c 'map(.name)' <<<"$OPTIONS_JSON")" == "$wanted" ]]; then
    echo "✅ Status field: ${#LIFECYCLE[@]} lifecycle options"
  else
    warn "Status options still differ from the lifecycle — check the project's settings"
  fi

  echo "→ Labels on $REPO"
  local name color desc
  while IFS='|' read -r name color desc; do
    [[ -n "$name" ]] || continue
    if gh label create "$name" --repo "$REPO" --color "$color" --description "$desc" --force >/dev/null; then
      echo "   ✓ $name"
    else
      warn "could not create label $name"
    fi
  done <<'LABELS'
type:feature|1D76DB|New functionality
type:bug|D73A4A|Something is broken
type:enhancement|A2EEEF|Improvement to existing functionality
type:chore|C5DEF5|Maintenance, tooling, dependencies
type:docs|0075CA|Documentation only
priority:critical|B60205|Blocks the current milestone
priority:high|D93F0B|Important for the current milestone
priority:medium|FBCA04|Nice to have this milestone
priority:low|0E8A16|Can wait for a later milestone
size:S|C2E0C6|Under 2 hours
size:M|BFDADC|2 to 6 hours
size:L|F9D0C4|6 to 16 hours
size:XL|E99695|Over 16 hours: split into sub-issues
lane:full|5319E7|Full lifecycle (default)
lane:fast-track|FEF2C0|Fast-track: starts at QA Scenarios
lane:express|EDEDED|Express: no runtime change, starts at Ready for Dev
needs-design|D876E3|UI surface: a mockup the owner approves before Arch Review / QA Scenarios
security|B60205|Touches auth, permissions or data exposure
breaking-change|D93F0B|Changes an existing contract
LABELS
  echo ""
  echo "✅ Board ready: $PROJECT_URL"
}

# ---------------------------------------------------------------- per-issue card lookup
Q_ISSUE_CARD='
query($owner: String!, $name: String!, $number: Int!) {
  repository(owner: $owner, name: $name) {
    issue(number: $number) {
      id state
      projectItems(first: 50) {
        nodes {
          id
          project { id }
          fieldValueByName(name: "Status") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
        }
      }
    }
  }
}'

issue_card() { # issue_card <number> — prints {issueId, itemId, status} for this board
  local out
  out="$(gql "$Q_ISSUE_CARD" "$(jq -n --arg o "$OWNER" --arg r "$REPO_NAME" --argjson n "$1" \
    '{owner: $o, name: $r, number: $n}')")" || die "cannot read issue #$1"
  jq -c --arg p "$PROJECT_ID" '.data.repository.issue
    | if . == null then null else
        { issueId: .id,
          item: ([.projectItems.nodes[] | select(.project.id == $p)] | first) }
        | { issueId, itemId: (.item.id // null), status: (.item.fieldValueByName.name // null) }
      end' <<<"$out"
}

cmd_status() {
  local n="${1:-}"
  [[ "$n" =~ ^[0-9]+$ ]] || die "usage: workflow-board.sh status <issue>"
  load_project
  local card; card="$(issue_card "$n")"
  [[ "$card" != "null" ]] || die "issue #$n not found in $REPO"
  if [[ "$(jq -r '.itemId' <<<"$card")" == "null" ]]; then
    echo "#$n: (not on board #$BOARD)"
  else
    echo "#$n: $(jq -r '.status // "(no status)"' <<<"$card")"
  fi
}

cmd_set_status() {
  local n="${1:-}" status="${2:-}" human="" decided=0 flag
  [[ "$n" =~ ^[0-9]+$ && -n "$status" ]] || die "usage: workflow-board.sh set-status <issue> \"<Status>\" [--decided]"
  for flag in "${@:3}"; do
    case "$flag" in
      --human)   human="--human" ;;
      --decided) decided=1 ;;
      *) die "unknown flag '$flag' (allowed: --decided, --human)" ;;
    esac
  done
  is_lifecycle_status "$status" || die "'$status' is not a lifecycle status (${LIFECYCLE[*]})"
  if [[ "$status" == "Done" && "$human" != "--human" ]]; then
    die "Only a human sets Done. If you are that human: workflow-board.sh set-status $n Done --human"
  fi
  load_project
  local option; option="$(require_status_option "$status")"
  local card; card="$(issue_card "$n")"
  [[ "$card" != "null" ]] || die "issue #$n not found in $REPO"
  local item old
  item="$(jq -r '.itemId // empty' <<<"$card")"
  old="$(jq -r '.status // "(no status)"' <<<"$card")"
  if [[ -z "$item" ]]; then
    item="$(gql 'mutation($p: ID!, $c: ID!) { addProjectV2ItemById(input: {projectId: $p, contentId: $c}) { item { id } } }' \
      "$(jq -n --arg p "$PROJECT_ID" --arg c "$(jq -r '.issueId' <<<"$card")" '{p: $p, c: $c}')" \
      | jq -r '.data.addProjectV2ItemById.item.id')" || die "could not add #$n to board #$BOARD"
    old="(added to board)"
  fi
  if [[ "$old" == "$GATE_STATUS" && "$status" != "$GATE_STATUS" && $decided -eq 0 ]]; then
    die "#$n is in $GATE_STATUS — an owner gate. Move it out only after the owner's pick is recorded on the issue, then: make board-status issue=$n status=\"$status\" decided=1"
  fi
  set_item_status "$item" "$option" || die "could not set #$n to $status"
  echo "✅ #$n: $old → $status"
}

# ---------------------------------------------------------------- sync
items_query() { # items_query <with-sub-issues: 1|0>
  local sub=""
  [[ "$1" == 1 ]] && sub='subIssues(first: 50) { totalCount nodes { number state stateReason repository { nameWithOwner } } }'
  printf '%s' "
query(\$id: ID!, \$cursor: String) {
  node(id: \$id) {
    ... on ProjectV2 {
      items(first: 100, after: \$cursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id
          fieldValueByName(name: \"Status\") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
          content {
            __typename
            ... on Issue { number state stateReason body repository { nameWithOwner } $sub }
          }
        }
      }
    }
  }
}"
}

fetch_items() { # writes a normalised JSON array of the board's issues to $TMP/items.json
  local with_sub=1 cursor="" page vars
  : > "$TMP/pages.jsonl"
  while :; do
    vars="$(jq -n --arg id "$PROJECT_ID" --arg c "$cursor" '{id: $id} + (if $c == "" then {} else {cursor: $c} end)')"
    if ! page="$(gql "$(items_query "$with_sub")" "$vars" 2>"$TMP/items.err")"; then
      if [[ $with_sub == 1 ]] && grep -qi 'subIssues' "$TMP/items.err"; then
        warn "this API does not expose sub-issues — parents are detected from '- [ ] #N' task lists only"
        with_sub=0; cursor=""; : > "$TMP/pages.jsonl"; continue
      fi
      cat "$TMP/items.err" >&2; return 1
    fi
    jq -c '.data.node.items.nodes[]' <<<"$page" >> "$TMP/pages.jsonl"
    [[ "$(jq -r '.data.node.items.pageInfo.hasNextPage' <<<"$page")" == "true" ]] || break
    cursor="$(jq -r '.data.node.items.pageInfo.endCursor' <<<"$page")"
  done
  # Children = GitHub sub-issues + body task-list lines that START with an issue ref
  # (`- [ ] #12 …`, `* [x] #12 …`). A label, a title or a bare `#N` in prose never counts.
  jq -s -c '
    map(select(.content.__typename == "Issue")
      | .content.repository.nameWithOwner as $r
      | { id,
          status: (.fieldValueByName.name // "(no status)"),
          number: .content.number,
          state: .content.state,
          reason: .content.stateReason,
          repo: $r,
          key: "\($r)#\(.content.number)",
          truncated: ((.content.subIssues.totalCount // 0) > ((.content.subIssues.nodes // []) | length)),
          children: (
            ( [ (.content.subIssues.nodes // [])[] | "\(.repository.nameWithOwner)#\(.number)" ]
              + [ (.content.body // "") | split("\n")[]
                  | capture("^\\s*[-*]\\s+\\[[ xX]\\]\\s+#(?<n>[0-9]+)\\b")?
                  | "\($r)#\(.n)" ] )
            | unique) }
      | .children = (.children - [.key]))
  ' "$TMP/pages.jsonl" > "$TMP/items.json"
}

Q_CHILD='
query($owner: String!, $name: String!, $number: Int!) {
  repository(owner: $owner, name: $name) {
    issue(number: $number) {
      state stateReason
      projectItems(first: 20) {
        nodes { fieldValueByName(name: "Status") { ... on ProjectV2ItemFieldSingleSelectValue { name } } }
      }
    }
  }
}'

declare -A CHILD_CACHE=()

# resolve_child <owner/repo#n> — {state, reason, status} from the board, else ONE per-issue query.
resolve_child() {
  local key="$1" found
  if [[ -n "${CHILD_CACHE[$key]+set}" ]]; then printf '%s' "${CHILD_CACHE[$key]}"; return 0; fi
  found="$(jq -c --arg k "$key" 'map(select(.key == $k)) | first
           | if . == null then null else {state, reason, status} end' "$TMP/items.json")"
  if [[ "$found" == "null" ]]; then
    local repo="${key%#*}" num="${key##*#}" out
    if out="$(gql "$Q_CHILD" "$(jq -n --arg o "${repo%%/*}" --arg r "${repo#*/}" --argjson n "$num" \
                 '{owner: $o, name: $r, number: $n}')" 2>"$TMP/child.err")"; then
      found="$(jq -c '.data.repository.issue
        | if . == null then null else
            [.projectItems.nodes[].fieldValueByName.name // empty] as $s
            | { state, reason: .stateReason,
                status: (($s | map(select(. == "Manual QA" or . == "Done")) | first) // ($s | first)) }
          end' <<<"$out")"
    else
      # A failed lookup never aborts the sync: the child counts as unresolved (= waiting).
      warn "could not resolve child $key — $(head -n1 "$TMP/child.err")"
      found="null"
    fi
  fi
  CHILD_CACHE[$key]="$found"
  printf '%s' "$found"
}

child_verdict() { # terminal | blocked (closed, not as completed) | waiting
  jq -r '
    if . == null then "waiting"
    elif .state == "CLOSED" and .reason != null and .reason != "COMPLETED" then "blocked"
    elif .status == "Manual QA" or .status == "Done" then "terminal"
    elif .state == "CLOSED" then "terminal"
    else "waiting" end' <<<"$1"
}

short_ref() { # owner/repo#n → #n for this repo
  if [[ "${1%#*}" == "$REPO" ]]; then printf '#%s' "${1##*#}"; else printf '%s' "$1"; fi
}

cmd_sync() {
  local apply=0
  case "${1:-}" in --apply) apply=1 ;; "") ;; *) die "usage: workflow-board.sh sync [--apply]" ;; esac
  load_project
  if [[ $apply == 1 ]]; then echo "Board sync — APPLYING changes (board #$BOARD)"
  else echo "Board sync — DRY RUN (board #$BOARD; pass --apply to write)"; fi
  echo ""
  fetch_items || die "could not read the items of board #$BOARD"

  local terminal_filter='(.status == "Manual QA" or .status == "Done")'
  local completed_filter='(.reason == null or .reason == "COMPLETED")'
  # Cards in the Design gate are never moved automatically — only after the owner's pick.
  local gate_filter="(.status == \"$GATE_STATUS\")"
  local human=0
  while IFS=$'\t' read -r num state; do
    [[ -n "$num" ]] || continue
    echo "  · #$num ($GATE_STATUS, ${state,,}) — owner gate, left alone; moves only after the owner's pick"
    human=$((human + 1))
  done < <(jq -r "map(select($gate_filter and (.state == \"CLOSED\" or (.children | length > 0))))
                  | sort_by(.number)[] | [.number, .state] | @tsv" "$TMP/items.json")
  jq -c "map(select($gate_filter | not))" "$TMP/items.json" > "$TMP/items.movable.json"

  # 1. Closed, not as completed (not planned / duplicate): reported, never moved — a human decides.
  while IFS=$'\t' read -r num status reason; do
    [[ -n "$num" ]] || continue
    echo "  · #$num ($status) closed as ${reason//_/ } — left alone, needs a human decision"
    human=$((human + 1))
  done < <(jq -r "map(select(.state == \"CLOSED\" and ($terminal_filter | not) and ($completed_filter | not)))
                  | sort_by(.number)[] | [.number, .status, .reason] | @tsv" "$TMP/items.movable.json")

  # 2. Closed as completed, card not at Manual QA / Done → move.
  : > "$TMP/moves.tsv"
  jq -r "map(select(.state == \"CLOSED\" and ($terminal_filter | not) and $completed_filter))
         | sort_by(.number)[] | [.id, .number, .status, \"closed as completed\"] | @tsv" \
    "$TMP/items.movable.json" >> "$TMP/moves.tsv"

  # 3. Open parents whose children are all done → move; otherwise report what they wait on.
  local id num status truncated children child verdict
  while IFS=$'\t' read -r id num status truncated children; do
    [[ -n "$id" ]] || continue
    local -a waiting=() blocked=()
    local done_n=0 total=0
    for child in $children; do
      total=$((total + 1))
      verdict="$(child_verdict "$(resolve_child "$child")")"
      case "$verdict" in
        terminal) done_n=$((done_n + 1)) ;;
        blocked)  blocked+=("$(short_ref "$child")") ;;
        *)        waiting+=("$(short_ref "$child")") ;;
      esac
    done
    local note="parent: $done_n/$total children done"
    ((${#waiting[@]})) && note+="; waiting on ${waiting[*]}"
    ((${#blocked[@]})) && note+="; closed but not completed: ${blocked[*]} — needs a human decision"
    [[ "$truncated" == "true" ]] && note+="; more than 50 sub-issues — not moved automatically"
    if ((${#waiting[@]} == 0 && ${#blocked[@]} == 0)) && [[ "$truncated" != "true" ]]; then
      printf '%s\t%s\t%s\t%s\n' "$id" "$num" "$status" "$note" >> "$TMP/moves.tsv"
    else
      ((${#blocked[@]})) && human=$((human + 1))
      echo "  · parent #$num ($status) stays — $note"
    fi
  done < <(jq -r "map(select(.state == \"OPEN\" and ($terminal_filter | not) and (.children | length > 0)))
                  | sort_by(.number)[] | [.id, .number, .status, .truncated, (.children | join(\" \"))] | @tsv" \
             "$TMP/items.movable.json")

  local moves; moves="$(grep -c . "$TMP/moves.tsv" || true)"
  [[ "$moves" == 0 ]] && echo "  ✓ no stale cards"

  local option="" failed=0 moved=0
  if [[ $apply == 1 && "$moves" != 0 ]]; then option="$(require_status_option "$TARGET_STATUS")"; fi
  while IFS=$'\t' read -r id num status note; do
    [[ -n "$id" ]] || continue
    if [[ $apply == 0 ]]; then
      echo "  → #$num  $status → $TARGET_STATUS  ($note)"
    elif set_item_status "$id" "$option" 2>"$TMP/set.err"; then
      moved=$((moved + 1)); echo "  ✓ #$num  $status → $TARGET_STATUS  ($note)"
    else
      failed=$((failed + 1)); echo "  ✗ #$num  FAILED — $(head -n1 "$TMP/set.err")" >&2
    fi
  done < "$TMP/moves.tsv"

  echo ""
  local tail=""
  ((human)) && tail=" $human card(s) need a human decision (closed as not planned/duplicate, or waiting in $GATE_STATUS)."
  if [[ $apply == 1 ]]; then
    local fail_note=""
    ((failed)) && fail_note=", $failed failure(s)"
    echo "Moved $moved card(s) to $TARGET_STATUS$fail_note.$tail"
  else
    echo "$moves card(s) would move to $TARGET_STATUS. Re-run with --apply (make board-sync-apply).$tail"
  fi
  # Board drift is never an error; only a failed write is.
  ((failed == 0))
}

# ---------------------------------------------------------------- main
cmd="${1:-help}"; shift || true
case "$cmd" in
  setup)      cmd_setup "$@" ;;
  status)     cmd_status "$@" ;;
  set-status) cmd_set_status "$@" ;;
  sync)       cmd_sync "$@" ;;
  help|-h|--help) usage ;;
  *) usage; exit 1 ;;
esac
