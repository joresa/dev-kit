#!/usr/bin/env bash
# dev-kit self-tests. Run: tests/run.sh   (CI runs the same script)
#
#  1. shellcheck on every shell script (skipped locally if shellcheck is missing)
#  2. every pack's own node:test suites
#  3. install matrix: each pack alone + everything together, then:
#       no unrendered {{PLACEHOLDERS}}, the three instruction files identical,
#       .claude/settings.json valid, `make help` works, .kit/kit.json lists the packs
#     every file the instruction file names is installed, and with every pack installed the
#     instruction file stays within its line budget
#  4. update semantics: a no-op update changes nothing; a locally edited kit file is kept
#     and the new version is written as <file>.kit-new; project text in CLAUDE.md survives
#  5. `kit add` pulls in dependencies
#  6. AI setup: Copilot mirrors, `kit skills` from a local source repo, `kit mcp`, catalogs
#  7. Claude Code plugin marketplace is valid and up to date with the packs
#  8. pre-push hook: bootstrap push of the default branch allowed once, refused afterwards
#  9. repo-setup against a fake gh: dry run, apply, idempotence, hand-made rules kept, doctor
# 10. bash 4 guard: every scripts/kit/*.sh a project receives refuses bash 3 with a clear message,
#     and `kit doctor` checks the bash on PATH
# 11. project files: .env.example, README, SECURITY.md, CODEOWNERS and the ADR folder are installed
#     once, never over an existing file; `--owner` fills CODEOWNERS and `kit doctor` reports a missing one
# 12. kit wrapper (scripts/kit/kit): KIT, then ../dev-kit, then a cached clone at the recorded
#     commit (for `update`, the latest release, or the newest commit); warns about a kit older than the project
# 13. local environment: make dev / services-up / services-down run their commands; dev fails when
#     unset, the services targets do nothing; the e2e CI job calls them
# 14. stack-node: check, test and e2e pass right after install, npm ci accepts the lockfile, the
#     project's own Makefile value wins; without a stack pack the message shows how to set them
# 15. stack-python: check, test and e2e pass right after install with nothing downloaded, .venv is
#     used when it exists, the project's own Makefile value wins, build output is ignored by git;
#     a second stack pack warns; the project slug is always a valid package name
# 16. after release: make deploy (needs DEPLOY_CMD and env=), the deploy workflow skeleton, the
#     observability checklist and audit dimension, incident and review templates
# 17. day-one steps: printed by init, written to docs/FIRST_STEPS.md, pack-scoped (a later pack
#     may replace a step by id), tracked by doctor; `make help` groups targets by pack
# 18. README quick start: the pack list it shows installs, and check, test and e2e pass with it
# 19. commit-msg hook: conventional subjects accepted, others refused, git's own commits exempt,
#     pack hooks in commit-msg.d run, and the hook's types match the instruction files
# 20. changelog: a heading for every version, VERSION on top
# 21. privacy scan: no email addresses, GitHub Project IDs or private terms in shipped content
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KIT="$ROOT/bin/kit"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/dev-kit-test.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

pass=0; fail=0
ok()  { pass=$((pass + 1)); printf '  ✅ %s\n' "$*"; }
bad() { fail=$((fail + 1)); printf '  ❌ %s\n' "$*"; }
check() { local msg="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$msg"; else bad "$msg"; fi; }

export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

echo "▶ shellcheck"
mapfile -t shells < <(
  { echo "$KIT"; echo "$ROOT/tests/run.sh"; echo "$ROOT/packs/core/files/scripts/kit/kit"
    find "$ROOT/packs" "$ROOT/tools" -type f \( -name '*.sh' -o -path '*/.githooks/*' \) ; } | sort -u)
if command -v shellcheck >/dev/null 2>&1; then
  for f in "${shells[@]}"; do
    if out="$(shellcheck -x "$f" 2>&1)"; then ok "shellcheck ${f#"$ROOT"/}"
    else bad "shellcheck ${f#"$ROOT"/}"; printf '%s\n' "$out" | sed 's/^/      /'; fi
  done
else
  echo "  (shellcheck not installed — syntax check only)"
  for f in "${shells[@]}"; do
    if [[ "$(head -1 "$f")" == *bash* ]]; then check "bash -n ${f#"$ROOT"/}" bash -n "$f"
    else check "sh -n ${f#"$ROOT"/}" sh -n "$f"; fi
  done
fi

echo "▶ pack unit tests"
mapfile -t node_tests < <(find "$ROOT/packs" -name '*.test.mjs' | sort)
if ((${#node_tests[@]})); then
  if node --test "${node_tests[@]}" > "$WORK/node-test.log" 2>&1; then ok "node --test (${#node_tests[@]} files)"
  else bad "node --test"; tail -40 "$WORK/node-test.log"; fi
fi

assert_project() { # assert_project <dir> <label>
  local d="$1" label="$2" left
  left="$(grep -rIl --exclude-dir=.git -E '\{\{[A-Z_]+\}\}' "$d" || true)"
  if [[ -z "$left" ]]; then ok "$label: placeholders rendered"; else bad "$label: unrendered placeholders in ${left//$d\//}"; fi
  check "$label: copilot-instructions == CLAUDE.md" cmp "$d/CLAUDE.md" "$d/.github/copilot-instructions.md"
  check "$label: AGENTS.md == CLAUDE.md" cmp "$d/CLAUDE.md" "$d/AGENTS.md"
  check "$label: settings.json is valid JSON" jq -e . "$d/.claude/settings.json"
  check "$label: make help" make -C "$d" help
  check "$label: git hooks active" test "$(git -C "$d" config core.hooksPath)" = .githooks
  check "$label: Copilot mirrors in sync (ai-sync --check)" node "$d/scripts/kit/core-ai-sync.mjs" --root "$d" --check
  # The instruction file sends the reader to files for one kind of work, so each must be there with
  # only this pack and what it requires. `<name>` and `*` paths are patterns, not files.
  local f missing=""
  # shellcheck disable=SC2016 # backticks are Markdown in the file being read
  while IFS= read -r f; do [[ -e "$d/$f" ]] || missing="$missing $f"; done \
    < <(grep -oE '`(\.claude|docs)/[A-Za-z0-9_./-]+`' "$d/CLAUDE.md" | tr -d '`' | sort -u)
  if [[ -z "$missing" ]]; then ok "$label: every file CLAUDE.md names is installed"; else bad "$label: CLAUDE.md names missing files:$missing"; fi
  local n_src n_out
  n_src="$( { find "$d/.claude/agents" -name '*.md' 2>/dev/null || true; } | wc -l | tr -d ' ')"
  n_out="$( { find "$d/.github/agents" -name '*.agent.md' 2>/dev/null || true; } | wc -l | tr -d ' ')"
  check "$label: every agent has a Copilot copy ($n_src)" test "$n_src" = "$n_out"
  while IFS= read -r f; do check "$label: $f is valid JSON" jq -e . "$d/$f"; done \
    < <(cd "$d" && find . -name '*.json' -not -path './.git/*' | sed 's|^\./||')
}

echo "▶ install matrix"
mapfile -t packs < <(for f in "$ROOT"/packs/*/pack.json; do jq -r .name "$f"; done)
for p in "${packs[@]}"; do
  d="$WORK/only-$p"
  if "$KIT" init "$d" --name "Test App" --repo test-owner/test-app --packs "$p" > "$WORK/init-$p.log" 2>&1; then
    ok "init --packs $p"; assert_project "$d" "$p"
  else bad "init --packs $p"; cat "$WORK/init-$p.log"; fi
done
all="$(IFS=,; echo "${packs[*]}")"
d="$WORK/all"
if "$KIT" init "$d" --name "Test App" --repo test-owner/test-app --packs "$all" > "$WORK/init-all.log" 2>&1; then
  ok "init --packs $all"; assert_project "$d" "all"
else bad "init all packs"; cat "$WORK/init-all.log"; fi
# An AI agent reads this file at the start of every session, so growth is a decision: move the text
# to a file loaded on demand (docs/PACK_AUTHORING.md), or raise the budget in the PR and say why.
INSTRUCTIONS_BUDGET=260
lines="$(wc -l < "$d/CLAUDE.md" | tr -d ' ')"
if ((lines <= INSTRUCTIONS_BUDGET)); then ok "all: CLAUDE.md is $lines lines (budget $INSTRUCTIONS_BUDGET)"
else bad "all: CLAUDE.md is $lines lines, over the budget of $INSTRUCTIONS_BUDGET (see docs/PACK_AUTHORING.md)"; fi

echo "▶ update semantics"
(
  cd "$d"
  git add -A && git commit -qm "chore: initial"
  "$KIT" update > "$WORK/update1.log" 2>&1
)
check "no-op update leaves the tree clean" test -z "$(git -C "$d" status --porcelain)"
echo "- project rule: keep me" >> "$d/CLAUDE.md"
echo "# local edit" >> "$d/make/core.mk"
cp "$d/make/core.mk" "$WORK/core.mk.edited"
"$KIT" update --project "$d" > "$WORK/update2.log" 2>&1 || true
check "project text in CLAUDE.md survives update" grep -q 'project rule: keep me' "$d/CLAUDE.md"
check "project text is propagated to AGENTS.md" grep -q 'project rule: keep me' "$d/AGENTS.md"
check "locally edited kit file is kept" cmp "$d/make/core.mk" "$WORK/core.mk.edited"
# The edited file equals the kit version + a line, so the kit version differs → .kit-new expected
# only when the kit ships a change. Simulate one by forgetting the recorded checksum.
jq '.files["make/core.mk"].sha = "stale"' "$d/.kit/kit.json" > "$d/.kit/kit.json.tmp" && mv "$d/.kit/kit.json.tmp" "$d/.kit/kit.json"
"$KIT" update --project "$d" > "$WORK/update3.log" 2>&1 || true
check "changed kit file with local edits → .kit-new" test -f "$d/make/core.mk.kit-new"

echo "▶ kit add"
d="$WORK/add"
"$KIT" init "$d" --name "Add Test" --repo test-owner/add-test > /dev/null 2>&1
last="${packs[-1]}"
if "$KIT" add "$last" --project "$d" > "$WORK/add.log" 2>&1; then
  ok "kit add $last"
  for dep in $(jq -r '.requires[]?' "$ROOT/packs/$last/pack.json"); do
    # shellcheck disable=SC2016 # $p is a jq variable
    check "kit add pulled dependency $dep" jq -e --arg p "$dep" '.packs | index($p)' "$d/.kit/kit.json"
  done
  assert_project "$d" "add"
else bad "kit add $last"; cat "$WORK/add.log"; fi

echo "▶ init options"
d="$WORK/hubopt"
if "$KIT" init "$d" --name "Hub Opt" --repo test-owner/hub-opt --hub artifact > /dev/null 2>&1; then
  check "--hub artifact recorded" test "$(jq -r .vars.HUB_TARGET "$d/.kit/kit.json")" = artifact
else bad "init --hub artifact"; fi
rejects_bad_hub() { ! "$KIT" init "$WORK/hubbad" --name X --repo a/b --hub ftp; }
check "--hub rejects unknown targets" rejects_bad_hub

echo "▶ day-one steps"
d="$WORK/steps"
"$KIT" init "$d" --name "Steps Test" --repo test-owner/steps-test --packs core > "$WORK/steps-init.log" 2>&1
check "init prints the numbered first steps" grep -q '^  1\. ' "$WORK/steps-init.log"
check "docs/FIRST_STEPS.md is installed" test -f "$d/docs/FIRST_STEPS.md"
check "core-only project lists no workflow step" bash -c "! grep -q 'board-setup' '$d/docs/FIRST_STEPS.md'"
check "core-only project creates the repository by hand" grep -q 'gh repo create test-owner/steps-test' "$d/docs/FIRST_STEPS.md"
"$KIT" add workflow --project "$d" > /dev/null 2>&1
check "adding workflow adds its steps" grep -q 'make board-setup' "$d/docs/FIRST_STEPS.md"
check "workflow replaces the repository step with make repo-setup" bash -c "grep -q 'make repo-setup' '$d/docs/FIRST_STEPS.md' && ! grep -q 'gh repo create' '$d/docs/FIRST_STEPS.md'"
check "the replaced step keeps its place, before the board step" bash -c "[ \"\$(grep -n 'make repo-setup' '$d/docs/FIRST_STEPS.md' | cut -d: -f1)\" -lt \"\$(grep -n 'make board-setup' '$d/docs/FIRST_STEPS.md' | cut -d: -f1)\" ]"
check "no step is listed twice" bash -c "[ \"\$(grep -c '^[0-9]*\. ' '$d/docs/FIRST_STEPS.md')\" = 6 ]"
doctor_out() { "$KIT" doctor --project "$d" 2>&1 || true; }
check "doctor: commit step open before the first commit" bash -c "$(declare -f doctor_out); d='$d'; KIT='$KIT'; doctor_out | grep -q '☐ Commit the installed files'"
git -C "$d" add -A && git -C "$d" commit -qm "chore: initial"
check "doctor: commit step done after the first commit" bash -c "$(declare -f doctor_out); d='$d'; KIT='$KIT'; doctor_out | grep -q '✅ Commit the installed files'"
git -C "$d" remote add origin https://example.invalid/test-owner/steps-test.git
check "doctor: repository step done once origin exists" bash -c "$(declare -f doctor_out); d='$d'; KIT='$KIT'; doctor_out | grep -q '✅ Create the repository'"
echo 'CHECK_CMD = true' >> "$d/Makefile"; echo 'TEST_CMD = true' >> "$d/Makefile"
check "doctor: commands step done once CHECK_CMD and TEST_CMD are set" bash -c "$(declare -f doctor_out); d='$d'; KIT='$KIT'; doctor_out | grep -q '✅ Set the three make commands'"
jq '.vars.BOARD_NUMBER = "7"' "$d/.kit/kit.json" > "$d/.kit/kit.json.tmp" && mv "$d/.kit/kit.json.tmp" "$d/.kit/kit.json"
check "doctor: board step done once BOARD_NUMBER is set" bash -c "$(declare -f doctor_out); d='$d'; KIT='$KIT'; doctor_out | grep -q '✅ Create the GitHub Project board'"
check "make help groups targets under the pack's name" bash -c "make -C '$d' help | grep -q 'workflow'"

echo "▶ AI setup"
d="$WORK/ai"
"$KIT" init "$d" --name "AI Test" --repo test-owner/ai-test > /dev/null 2>&1
# A local skill source repository stands in for GitHub so the test runs offline.
src="$WORK/skill-src"
mkdir -p "$src/skills/demo-skill/references"
printf -- '---\nname: demo-skill\ndescription: A demo. Use in tests.\nallowed-tools: Bash\n---\n# Demo\n' > "$src/skills/demo-skill/SKILL.md"
echo "ref" > "$src/skills/demo-skill/references/r.md"
echo "Demo licence" > "$src/LICENSE"
git -C "$src" init -q && git -C "$src" add -A && git -C "$src" commit -qm src
sha1="$(git -C "$src" rev-parse HEAD)"
jq -n --arg r "file://$src" --arg s "$sha1" \
  '{"demo-skill": {repo: $r, path: "skills/demo-skill", ref: $s, license: "MIT", description: "demo"}}' > "$WORK/skills.json"
export KIT_SKILLS_CATALOG="$WORK/skills.json"
if "$KIT" skills add demo-skill --project "$d" > "$WORK/skills.log" 2>&1; then ok "kit skills add"
else bad "kit skills add"; cat "$WORK/skills.log"; fi
check "skill copied with its references" test -f "$d/.claude/skills/demo-skill/references/r.md"
check "repository licence kept with the skill" grep -q 'Demo licence' "$d/.claude/skills/demo-skill/LICENSE.txt"
check "source pinned in .kit/kit.json" test "$(jq -r '.skills["demo-skill"].ref' "$d/.kit/kit.json")" = "$sha1"
check "skill mirrored for Copilot" test -f "$d/.github/skills/demo-skill/SKILL.md"
check "Copilot copy drops Claude-only keys" bash -c "! grep -q allowed-tools '$d/.github/skills/demo-skill/SKILL.md'"
echo "edit" >> "$d/.claude/skills/demo-skill/SKILL.md"
refuses_edited() { ! "$KIT" skills update demo-skill --project "$d" > /dev/null 2>&1; }
check "update refuses to overwrite a locally edited skill" refuses_edited
check "update --force replaces it" "$KIT" skills update demo-skill --force --project "$d"
check "removing the edit restored the source" bash -c "! grep -q '^edit' '$d/.claude/skills/demo-skill/SKILL.md'"
check "kit skills remove" "$KIT" skills remove demo-skill --project "$d"
check "removed skill's Copilot copy is gone" test ! -e "$d/.github/skills/demo-skill"
not_ours() { mkdir -p "$d/.claude/skills/demo-skill" && ! "$KIT" skills add demo-skill --project "$d" > /dev/null 2>&1; }
check "add refuses a skill folder kit did not install" not_ours
unset KIT_SKILLS_CATALOG
check "kit mcp add playwright,context7" "$KIT" mcp add playwright,context7 --project "$d"
check ".mcp.json has both servers" jq -e '.mcpServers.playwright and .mcpServers.context7' "$d/.mcp.json"
jq '.mcpServers.playwright.args = ["custom"]' "$d/.mcp.json" > "$d/.mcp.tmp" && mv "$d/.mcp.tmp" "$d/.mcp.json"
"$KIT" mcp add playwright --project "$d" > /dev/null 2>&1
check "kit mcp add keeps an existing entry" jq -e '.mcpServers.playwright.args == ["custom"]' "$d/.mcp.json"
rejects_mcp() { ! "$KIT" mcp add nope --project "$d" > /dev/null 2>&1; }
check "kit mcp add rejects unknown servers" rejects_mcp
check "skills catalog: every entry pinned to a full commit SHA" \
  jq -e 'to_entries | all(.value.ref | test("^[0-9a-f]{40}$")) and all(.value.license | length > 0) and all(.key | test("^[a-z0-9-]{1,64}$"))' "$ROOT/catalog/skills.json"
check "MCP catalog: no literal secrets (headers and env use \${VAR})" \
  jq -e '[.[].server | (.headers // {}), (.env // {}) | .[]] | all(test("\\$\\{[A-Z0-9_]+\\}"))' "$ROOT/catalog/mcp.json"

echo "▶ plugin marketplace"
if [[ -f "$ROOT/.claude-plugin/marketplace.json" ]]; then
  check "marketplace.json is valid JSON" jq -e '.name and .owner.name and (.plugins | length > 0)' "$ROOT/.claude-plugin/marketplace.json"
  while IFS= read -r src_dir; do
    check "plugin $src_dir exists with plugin.json" jq -e .name "$ROOT/$src_dir/.claude-plugin/plugin.json"
  done < <(jq -r '.plugins[].source' "$ROOT/.claude-plugin/marketplace.json")
  out="$WORK/plugins"
  if bash "$ROOT/tools/build-plugins.sh" "$out" > "$WORK/plugins.log" 2>&1; then
    check "plugins/ is up to date with the packs (tools/build-plugins.sh)" diff -r -x .DS_Store "$ROOT/plugins" "$out"
  else bad "tools/build-plugins.sh"; cat "$WORK/plugins.log"; fi
  if command -v claude >/dev/null 2>&1; then
    check "claude plugin validate ." claude plugin validate "$ROOT"
  fi
fi

echo "▶ pre-push hook"
# A local bare repository stands in for GitHub. `gh` is hidden so the issue-exists check
# (which needs the network) is skipped the same way on every machine.
d="$WORK/push"; remote="$WORK/push-remote.git"
"$KIT" init "$d" --name "Push Test" --repo test-owner/push-test > /dev/null 2>&1
git init -q --bare "$remote"
nogh="$WORK/nogh"; mkdir -p "$nogh"
for t in git sh sed grep cat node env dirname basename; do
  p="$(command -v "$t" || true)"; [[ -z "$p" ]] || ln -sf "$p" "$nogh/$t"
done
push() { (cd "$d" && PATH="$nogh" git push "$@") > "$WORK/push.log" 2>&1; }
no_push() { ! push "$@"; }
(
  cd "$d"
  git remote add origin "$remote"
  git add -A && git commit -qm "chore: initial commit"
)
check "first push of the default branch to an empty remote is allowed" push -u origin main
check "the bootstrap commit reached the remote" git -C "$remote" rev-parse --verify -q refs/heads/main
(cd "$d" && git checkout -q -b feature/1-demo && git commit -q --allow-empty -m "feat: demo")
check "issue-numbered branch is pushed" push -u origin feature/1-demo
check "later push of the default branch from another branch is refused" no_push origin feature/1-demo:main
check "deleting the default branch is refused" no_push origin --delete main
(cd "$d" && git checkout -q -b scratch)
check "branch without an issue number is refused" no_push origin scratch
(cd "$d" && git tag v0.0.1)
check "a tag is pushed without a branch check" push origin v0.0.1
(cd "$d" && git checkout -q main && git reset -q --hard feature/1-demo)
check "later push of the default branch itself is refused" no_push origin main
check "deleting a merged work branch from the default branch is allowed" push origin --delete feature/1-demo
check "the remote default branch still holds only the bootstrap commit" \
  test "$(git -C "$remote" rev-list --count refs/heads/main)" = 1

echo "▶ repo-setup (workflow pack, stubbed gh)"
# A fake `gh` keeps the "GitHub" state in files and a local bare repository is the remote, so the
# whole flow (create, first push, merge settings, ruleset) runs offline. Every call is logged.
d="$WORK/reposetup"; state="$WORK/gh-state"; fake="$WORK/fakegh"
mkdir -p "$state" "$fake"
git init -q --bare "$state/remote.git"
cat > "$fake/gh" <<'GH'
#!/usr/bin/env bash
# Test double for the GitHub CLI: only the calls workflow-repo.sh and kit doctor make.
set -euo pipefail
S="$FAKE_GH_STATE"
echo "$*" >> "$S/log"
not_found() { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
case "$1" in
  auth) exit 0 ;;
  config) echo https; exit 0 ;;
  repo) [[ "$2" == create ]] && { touch "$S/repo"; exit 0; } ;;
  api)
    shift; method=GET; path=""; jqf=""
    while [[ $# -gt 0 ]]; do
      case "$1" in
        -X) method="$2"; shift 2 ;;
        --input) shift 2 ;;
        --jq) jqf="$2"; shift 2 ;;
        *) path="$1"; shift ;;
      esac
    done
    out=""
    case "$method $path" in
      "GET repos/"*/rulesets\?*)
        [[ -f "$S/repo" ]] || not_found
        if [[ -f "$S/ruleset.json" ]]; then out="$(jq -c '[{id: 1, name: .name}]' "$S/ruleset.json")"; else out='[]'; fi ;;
      "GET repos/"*/rulesets/1) out="$(cat "$S/ruleset.json")" ;;
      "POST repos/"*/rulesets|"PUT repos/"*/rulesets/1)
        [[ ! -f "$S/plan-refusal" ]] || { echo "gh: Upgrade to GitHub Pro or make this repository public to enable this feature. (HTTP 403)" >&2; exit 1; }
        cat > "$S/ruleset.json"; out='{}' ;;
      "GET repos/"*/rules/branches/*)
        if [[ -f "$S/ruleset.json" ]]; then out="$(jq -c '.rules' "$S/ruleset.json")"; else out='[]'; fi ;;
      "GET repos/"*/branches/*) out='{"protected": false}' ;;
      "PATCH repos/"*) cat > "$S/merge.json"; out='{}' ;;
      "GET repos/"*)
        [[ -f "$S/repo" ]] || not_found
        squash_only=false; [[ ! -f "$S/merge.json" ]] || squash_only=true
        out="$(jq -n --arg url "$S/remote.git" --argjson so "$squash_only" \
          '{private: true, clone_url: $url, ssh_url: $url, allow_squash_merge: true, allow_merge_commit: ($so | not), allow_rebase_merge: ($so | not)}')" ;;
      *) echo "fake gh: unexpected api call: $method $path" >&2; exit 1 ;;
    esac
    if [[ -n "$jqf" ]]; then jq -r "$jqf" <<<"$out"; else printf '%s\n' "$out"; fi
    exit 0 ;;
esac
echo "fake gh: unexpected call: $*" >&2; exit 1
GH
chmod +x "$fake/gh"
"$KIT" init "$d" --name "Repo Setup" --repo test-owner/repo-setup --packs workflow,cicd-actions > "$WORK/reposetup-init.log" 2>&1
check "kit init names repo-setup as the next step" grep -q 'make repo-setup' "$WORK/reposetup-init.log"
(cd "$d" && git add -A && git commit -qm "chore: initial commit")
rs() { (cd "$d" && PATH="$fake:$PATH" FAKE_GH_STATE="$state" make --no-print-directory repo-setup "$@") > "$WORK/rs.log" 2>&1; }
no_rs() { ! rs "$@"; }
writes() { grep -cE '^(repo create|api .*-X (POST|PUT|PATCH))' "$state/log" || true; }
ruleset() { jq -e "$1" "$state/ruleset.json"; }

check "dry run succeeds" rs
check "dry run announces all five changes" test "$(grep -c '^• would ' "$WORK/rs.log")" = 5
check "dry run changes nothing on GitHub" test "$(writes)" = 0
check "dry run adds no remote" test -z "$(git -C "$d" remote)"

check "apply succeeds" rs apply=1
check "apply created the repository" test -f "$state/repo"
check "apply pushed the first commit" git -C "$state/remote.git" rev-parse --verify -q refs/heads/main
check "apply made squash the only merge method" \
  jq -e '.allow_squash_merge and (.allow_merge_commit | not) and (.allow_rebase_merge | not)' "$state/merge.json"
check "ruleset is active on the default branch" \
  ruleset '.enforcement == "active" and .conditions.ref_name.include == ["~DEFAULT_BRANCH"]'
check "ruleset requires a pull request, forbids force-push and deletion" \
  ruleset '[.rules[].type] | index("pull_request") != null and index("non_fast_forward") != null and index("deletion") != null'
check "ruleset requires the CI result check" \
  ruleset '[.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context] == ["CI result"]'
check "ruleset asks for 0 approvals by default" \
  ruleset '[.rules[] | select(.type == "pull_request")][0].parameters.required_approving_review_count == 0'

before="$(writes)"
check "second apply succeeds" rs apply=1
check "second apply reports nothing to do" grep -q '^Nothing to do' "$WORK/rs.log"
check "second apply writes nothing" test "$(writes)" = "$before"

# Somebody tightens the ruleset by hand: another required check, code-owner review, an extra rule.
jq '(.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) += [{context: "Extra"}]
    | (.rules[] | select(.type == "pull_request") | .parameters.require_code_owner_review) = true
    | .rules += [{type: "required_linear_history"}]' "$state/ruleset.json" > "$state/r.tmp" && mv "$state/r.tmp" "$state/ruleset.json"
check "hand-made additions count as in place" bash -c "cd '$d' && PATH='$fake:$PATH' FAKE_GH_STATE='$state' make --no-print-directory repo-setup | grep -q '^Nothing to do'"
check "reviews=2 applies" rs apply=1 reviews=2
check "reviews=2 is recorded" ruleset '[.rules[] | select(.type == "pull_request")][0].parameters.required_approving_review_count == 2'
check "the update kept the extra required check" \
  ruleset '[.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context] | sort == ["CI result", "Extra"]'
check "the update kept code-owner review and the extra rule" \
  ruleset '([.rules[] | select(.type == "pull_request")][0].parameters.require_code_owner_review == true) and ([.rules[].type] | index("required_linear_history") != null)'
check "a later run without reviews= keeps the count" rs apply=1
check "… and reports nothing to do" grep -q '^Nothing to do' "$WORK/rs.log"

check "kit doctor reports the protected branch" bash -c "PATH='$fake:$PATH' FAKE_GH_STATE='$state' '$KIT' doctor --project '$d' 2>&1 | grep -q 'main is protected on GitHub'"
rm "$state/ruleset.json"
check "kit doctor warns about an unprotected branch" bash -c "PATH='$fake:$PATH' FAKE_GH_STATE='$state' '$KIT' doctor --project '$d' 2>&1 | grep -q 'not protected on GitHub'"
touch "$state/plan-refusal"
check "a plan refusal stops the run" no_rs apply=1
check "… and says why" grep -q 'needs a paid GitHub plan' "$WORK/rs.log"
check "bad option values are rejected" no_rs reviews=many

echo "▶ bash 4 guard"
mapfile -t kit_scripts < <(find "$ROOT/packs" -path '*/files/scripts/kit/*.sh' | sort)
for f in "${kit_scripts[@]}"; do
  check "guard in ${f#"$ROOT"/}" grep -q 'BASH_VERSINFO\[0\] < 4' "$f"
done
# Running the guard needs a bash 3, which only macOS has (/bin/bash); elsewhere the check above stands.
if [[ -x /bin/bash ]] && (($(/bin/bash -c 'echo "${BASH_VERSINFO[0]}"') < 4)); then
  for f in "${kit_scripts[@]}"; do
    rc=0; out="$(/bin/bash "$f" 2>&1)" || rc=$?
    if [[ $rc -eq 1 && "$out" == *"needs bash 4+"* && "$out" != *"syntax error"* ]]; then ok "bash 3 gets the message from ${f##*/}"
    else bad "bash 3 gets the message from ${f##*/} (exit $rc): $out"; fi
  done
else
  echo "  (no bash 3 on this machine — the guard is not run)"
fi
d="$WORK/bashguard"
"$KIT" init "$d" --name "Bash Test" --repo test-owner/bash-test --packs core > /dev/null 2>&1
check "kit doctor accepts the bash on PATH" bash -c "'$KIT' doctor --project '$d' 2>&1 | grep -q '✅ bash [0-9]* on PATH'"
oldbash="$WORK/oldbash"; mkdir -p "$oldbash"
printf '#!/bin/sh\necho 3\n' > "$oldbash/bash"; chmod +x "$oldbash/bash"
# kit itself runs on the real bash; only the `bash` it finds on PATH is the old one
check "kit doctor warns about bash 3 on PATH" bash -c "PATH='$oldbash:$PATH' '$BASH' '$KIT' doctor --project '$d' 2>&1 | grep -q 'bash on PATH is 3'"
doctor_fails() { ! PATH="$oldbash:$PATH" "$BASH" "$KIT" doctor --project "$d" > /dev/null 2>&1; }
check "kit doctor exits non-zero with bash 3 on PATH" doctor_fails

echo "▶ project files"
d="$WORK/pfiles"
"$KIT" init "$d" --name "Files Test" --repo test-owner/files-test --packs workflow --owner test-owner > /dev/null 2>&1
for f in .env.example README.md SECURITY.md .github/CODEOWNERS docs/architecture/README.md docs/architecture/TEMPLATE.md; do
  check "init installs $f" test -s "$d/$f"
done
check "--owner is written to CODEOWNERS, with the @" grep -qx '\* @test-owner' "$d/.github/CODEOWNERS"
check "kit doctor accepts a CODEOWNERS with an owner" bash -c "'$KIT' doctor --project '$d' 2>&1 | grep -q 'CODEOWNERS names an owner'"
check "the architect agent points at the template and the index" grep -q 'docs/architecture/TEMPLATE.md' "$d/.claude/agents/solutions-architect.md"
no_adr_yet() { ! ls "$d"/docs/architecture/ADR-*.md > /dev/null 2>&1; }
check "the template does not count as an ADR number" no_adr_yet
echo "mine" > "$d/README.md"; echo "* @someone-else" > "$d/.github/CODEOWNERS"; rm "$d/SECURITY.md"
"$KIT" update --project "$d" > /dev/null 2>&1
check "update keeps an edited README" grep -qx 'mine' "$d/README.md"
check "update keeps an edited CODEOWNERS" grep -qx '\* @someone-else' "$d/.github/CODEOWNERS"
check "update leaves no .kit-new beside project-owned files" bash -c "! ls '$d'/README.md.kit-new '$d'/.github/CODEOWNERS.kit-new 2>/dev/null | grep -q ."
check "update restores a deleted file" test -s "$d/SECURITY.md"
d="$WORK/pfiles-existing"; mkdir -p "$d/.github"
echo "already here" > "$d/README.md"; echo "KEY=placeholder" > "$d/.env.example"; echo "* @first" > "$d/.github/CODEOWNERS"
"$KIT" init "$d" --name "Existing Test" --repo test-owner/existing-test --packs core --owner test-owner > /dev/null 2>&1
check "init keeps an existing README" grep -qx 'already here' "$d/README.md"
check "init keeps an existing .env.example" grep -qx 'KEY=placeholder' "$d/.env.example"
check "init keeps an existing CODEOWNERS" grep -qx '\* @first' "$d/.github/CODEOWNERS"
d="$WORK/pfiles-noowner"
"$KIT" init "$d" --name "No Owner" --repo test-owner/no-owner --packs core > /dev/null 2>&1
check "kit doctor reports a CODEOWNERS without an owner" bash -c "'$KIT' doctor --project '$d' 2>&1 | grep -q 'CODEOWNERS has no default owner'"
check "a missing owner does not fail kit doctor" "$KIT" doctor --project "$d"
rejects_owner() { ! "$KIT" init "$WORK/pfiles-bad" --name X --repo a/b --owner "not a handle" > /dev/null 2>&1; }
check "--owner rejects a value that is not a handle" rejects_owner
# a project installed before CODE_OWNER existed: update must still render the new file
jq 'del(.vars.CODE_OWNER)' "$d/.kit/kit.json" > "$d/.kit/kit.json.tmp" && mv "$d/.kit/kit.json.tmp" "$d/.kit/kit.json"
rm "$d/.github/CODEOWNERS"
"$KIT" update --project "$d" > /dev/null 2>&1
check "update renders CODEOWNERS for a project without the variable" bash -c "test -s '$d/.github/CODEOWNERS' && ! grep -q '{{' '$d/.github/CODEOWNERS'"

echo "▶ kit wrapper"
# A stand-in kit: bin/kit prints which kit ran and what it was given, so each lookup is visible.
fake_kit() { # fake_kit <dir> <label> <version>
  mkdir -p "$1/bin"
  printf '#!/bin/sh\necho "ran=%s args=$*"\n' "$2" > "$1/bin/kit"; chmod +x "$1/bin/kit"
  echo "$3" > "$1/VERSION"
}
wk="$WORK/wrapper"; d="$wk/app"
"$KIT" init "$d" --name "Wrapper Test" --repo test-owner/wrapper-test --packs core > /dev/null 2>&1
proj_version="$(jq -r .kitVersion "$d/.kit/kit.json")"
check "the wrapper is installed and executable" test -x "$d/scripts/kit/kit"
fake_kit "$wk/named" named "$proj_version"
origin="$wk/origin"; fake_kit "$origin" pinned "$proj_version"
git -C "$origin" init -q -b main && git -C "$origin" add -A && git -C "$origin" commit -qm "pinned"
pinned="$(git -C "$origin" rev-parse HEAD)"
fake_kit "$origin" newest "$proj_version"; git -C "$origin" commit -qam "newest"
jq --arg c "$pinned" '.kitCommit = $c' "$d/.kit/kit.json" > "$d/.kit/kit.json.tmp" && mv "$d/.kit/kit.json.tmp" "$d/.kit/kit.json"
wrap() { (cd "$d" && env -u KIT KIT_REPO="$origin" KIT_CACHE="$wk/cache" "$@" 2>&1); }
check "3. no KIT and no ../dev-kit: clones, and doctor runs the recorded commit" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; wrap scripts/kit/kit doctor | grep -q 'ran=pinned args=doctor --project'"
check "   update runs the newest kit from the cache" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; wrap scripts/kit/kit update | grep -q 'ran=newest args=update --project'"
check "   and doctor goes back to the recorded commit" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; wrap scripts/kit/kit doctor | grep -q 'ran=pinned'"
check "   make kit-add passes the pack through" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; wrap make --no-print-directory kit-add pack=guards | grep -q 'ran=pinned args=add guards --project'"
no_pack() { ! (cd "$d" && make --no-print-directory kit-add > /dev/null 2>&1); }
check "   make kit-add without pack= is refused" no_pack
jq '.kitCommit = "0000000"' "$d/.kit/kit.json" > "$d/.kit/kit.json.tmp" && mv "$d/.kit/kit.json.tmp" "$d/.kit/kit.json"
check "   an unknown recorded commit falls back to the newest, and says so" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; out=\"\$(wrap scripts/kit/kit doctor)\"; grep -q 'ran=newest' <<<\"\$out\" && grep -q 'is not in' <<<\"\$out\""
git -C "$origin" tag v0.0.9
check "   a release older than the project is not used by update" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; out=\"\$(wrap scripts/kit/kit update)\"; grep -q 'ran=newest' <<<\"\$out\" && grep -q 'newer than the latest release (v0.0.9)' <<<\"\$out\""
fake_kit "$origin" released 99.10.0; git -C "$origin" commit -qam "released"; git -C "$origin" tag -a -m release v99.10.0
git -C "$origin" tag v99.9.0 "$pinned"; git -C "$origin" tag v100.0.0-rc.1 "$pinned"; git -C "$origin" tag vnext "$pinned"
fake_kit "$origin" unreleased 99.11.0; git -C "$origin" commit -qam "unreleased"
check "   update runs the latest release, not a newer commit, a lower tag or a pre-release" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; wrap scripts/kit/kit update | grep -q 'ran=released args=update --project'"
fake_kit "$wk/dev-kit" sibling "$proj_version"
check "2. ../dev-kit wins over the cache" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; wrap scripts/kit/kit doctor | grep -q 'ran=sibling'"
check "1. KIT wins over ../dev-kit" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; wrap env KIT='$wk/named' make --no-print-directory kit-doctor | grep -q 'ran=named args=doctor'"
check "a kit as new as the project gives no warning" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; ! wrap env KIT='$wk/named' scripts/kit/kit doctor | grep -q 'older than'"
fake_kit "$wk/old" old 0.0.1
check "a kit older than the project is reported" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; wrap env KIT='$wk/old' scripts/kit/kit doctor | grep -q 'is 0.0.1, older than this project'"
bad_kit() { ! (cd "$d" && KIT="$wk/nowhere" scripts/kit/kit doctor > /dev/null 2>&1); }
check "KIT pointing at nothing is an error, not a silent fallback" bad_kit
check "the real kit runs through the wrapper" bash -c "cd '$d' && KIT='$ROOT' scripts/kit/kit doctor 2>&1 | grep -q 'kit version:'"
if [[ -x /bin/bash ]] && (($(/bin/bash -c 'echo "${BASH_VERSINFO[0]}"') < 4)); then
  check "the wrapper itself runs on bash 3" bash -c "$(declare -f wrap); d='$d' origin='$origin' wk='$wk'; wrap env KIT='$wk/named' /bin/bash scripts/kit/kit doctor | grep -q 'ran=named'"
fi

echo "▶ local environment"
d="$WORK/localenv"
"$KIT" init "$d" --name "Local Env" --repo test-owner/local-env --packs cicd-actions > /dev/null 2>&1
mk() { make --no-print-directory -C "$d" "$@" 2>&1; }
dev_unset() { local out; out="$(mk dev)" && return 1; grep -q 'DEV_CMD is not set' <<<"$out"; }
check "make dev fails with the 'not set' message" dev_unset
check "make dev runs DEV_CMD" bash -c "$(declare -f mk); d='$d'; mk dev DEV_CMD='echo app-started' | grep -qx 'app-started'"
for t in up down; do
  var="SERVICES_$(tr '[:lower:]' '[:upper:]' <<<"$t")_CMD"
  check "make services-$t does nothing, and says so, when unset" bash -c "$(declare -f mk); d='$d'; mk services-$t | grep -q '$var is not set'"
  check "make services-$t runs $var" bash -c "$(declare -f mk); d='$d'; mk services-$t $var='echo services-$t-ran' | grep -qx 'services-$t-ran'"
done
up_fails() { ! mk services-up SERVICES_UP_CMD=false > /dev/null; }
check "a failing SERVICES_UP_CMD fails the target" up_fails
echo 'DEV_CMD = echo from-makefile' >> "$d/Makefile"
check "DEV_CMD set in the Makefile is used" bash -c "$(declare -f mk); d='$d'; mk dev | grep -qx 'from-makefile'"
check "make help lists the three targets" bash -c "$(declare -f mk); d='$d'; out=\"\$(mk help)\"; grep -q 'Run the project locally' <<<\"\$out\" && grep -q 'services-up' <<<\"\$out\" && grep -q 'services-down' <<<\"\$out\""
ci="$d/.github/workflows/ci.yml"
e2e_job_order() { [[ "$(grep -nE 'run: make (services-up|e2e|services-down)$' "$ci" | sed 's/.*make //' | tr '\n' ' ')" == "services-up e2e services-down " ]]; }
check "the e2e CI job runs services-up, e2e, services-down in that order" e2e_job_order
check "the instructions carry the seed-data rule" grep -q 'never production data' "$d/CLAUDE.md"

echo "▶ stack-node"
d="$WORK/stacknode"
"$KIT" init "$d" --name "Stack Node" --repo test-owner/stack-node --packs cicd-actions,stack-node > /dev/null 2>&1
for f in .nvmrc package.json package-lock.json make/stack.mk src/app.mjs e2e/health.test.mjs; do
  check "stack-node installs $f" test -s "$d/$f"
done
check "package.json is valid and named after the project" jq -e '.name == "stack-node" and .scripts.check and .scripts.test and .scripts.e2e and .scripts.dev' "$d/package.json"
for t in check test e2e; do
  check "make $t passes on a fresh install" make --no-print-directory -C "$d" "$t"
done
check "make dev is set (not run here: it does not exit)" bash -c "make --no-print-directory -n -C '$d' dev | grep -qx 'npm run dev'"
if command -v npm >/dev/null 2>&1; then
  check "npm ci accepts the lockfile" bash -c "cd '$d' && npm ci --ignore-scripts --no-audit --no-fund"
fi
echo 'export const broken = ;' > "$d/src/broken.mjs"
check_fails() { ! make --no-print-directory -C "$d" check > /dev/null 2>&1; }
check "make check fails on a syntax error" check_fails
rm "$d/src/broken.mjs"
sed -i.bak 's/^TEST_CMD  ?=$/TEST_CMD  ?= echo project-own-test/' "$d/Makefile" && rm "$d/Makefile.bak"
check "a command set in the project's Makefile wins over the stack pack" bash -c "make --no-print-directory -C '$d' test | grep -qx 'project-own-test'"
check "the instructions have the stack section" grep -q '^## Stack: Node' "$d/CLAUDE.md"
d="$WORK/nostack"
"$KIT" init "$d" --name "No Stack" --repo test-owner/no-stack --packs core > /dev/null 2>&1
check "without a stack pack, make check shows how to set the commands" bash -c "make --no-print-directory -C '$d' check 2>&1 | grep -q 'Example, in Makefile:  CHECK_CMD = '"
"$KIT" add stack-node --project "$d" > /dev/null 2>&1
check "kit add stack-node makes make check pass in an existing project" make --no-print-directory -C "$d" check

echo "▶ stack-python"
d="$WORK/stackpython"
"$KIT" init "$d" --name "Stack Python" --repo test-owner/stack-python --packs cicd-actions,stack-python > /dev/null 2>&1
for f in .python-version pyproject.toml requirements.txt requirements-dev.txt make/stack.mk src/app/main.py e2e/test_health.py; do
  check "stack-python installs $f" test -s "$d/$f"
done
check "pyproject.toml is named after the project" grep -qx 'name = "stack-python"' "$d/pyproject.toml"
check "the instructions have the stack section" grep -q '^## Stack: Python' "$d/CLAUDE.md"
check "make dev is set (not run here: it does not exit)" bash -c "make --no-print-directory -n -C '$d' dev | grep -qx 'PYTHONPATH=src python3 -m app.server'"
if command -v python3 >/dev/null 2>&1; then
  for t in check test e2e; do
    check "make $t passes on a fresh install" make --no-print-directory -C "$d" "$t"
  done
  py_ignored() { [[ -d "$d/src/app/__pycache__" ]] && ! git -C "$d" status --porcelain -uall | grep -c '__pycache__' > /dev/null; }
  check "compiled files are ignored by git" py_ignored
  echo 'def broken(:' > "$d/src/app/broken.py"
  py_check_fails() { ! make --no-print-directory -C "$d" check > /dev/null 2>&1; }
  check "make check fails on a syntax error" py_check_fails
  rm "$d/src/app/broken.py"
  sed -i.bak 's/"ok"/"down"/' "$d/src/app/main.py"
  py_target_fails() { ! make --no-print-directory -C "$d" "$1" > /dev/null 2>&1; }
  check "make test fails when the app is wrong" py_target_fails test
  check "make e2e fails when the app is wrong" py_target_fails e2e
  mv "$d/src/app/main.py.bak" "$d/src/app/main.py"
else
  echo "  (python3 not installed — the make targets are not run)"
fi
mkdir -p "$d/.venv/bin" && : > "$d/.venv/bin/python"
check "the make targets use .venv when it exists" bash -c "make --no-print-directory -n -C '$d' test | grep -q ' .venv/bin/python -m unittest'"
echo 9.9 > "$d/.python-version"
py_wrong_version() { local out; out="$(make --no-print-directory -C "$d" "$1" 2>&1)" && return 1; grep -q 'Python 9.9 not found' <<<"$out"; }
for t in stack-install stack-lock; do check "make $t refuses a Python other than .python-version" py_wrong_version "$t"; done
if command -v python3 >/dev/null 2>&1; then
  python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])' > "$d/.python-version"
  echo 'some-package==1.0' > "$d/requirements.txt"
  py_lock_refuses() { local out; out="$(make --no-print-directory -C "$d" stack-lock 2>&1)" && return 1; grep -q 'written by hand' <<<"$out" && grep -qx 'some-package==1.0' "$d/requirements.txt"; }
  check "make stack-lock keeps a hand-written requirements.txt" py_lock_refuses
fi
rm -r "$d/.venv"
sed -i.bak 's/^TEST_CMD  ?=$/TEST_CMD  ?= echo project-own-test/' "$d/Makefile" && rm "$d/Makefile.bak"
check "a command set in the project's Makefile wins over the stack pack" bash -c "make --no-print-directory -C '$d' test | grep -qx 'project-own-test'"
d="$WORK/twostacks"
"$KIT" init "$d" --name "Café (é)" --repo test-owner/two-stacks --packs stack-node > "$WORK/one-stack.log" 2>&1
check "one stack pack gives no warning" bash -c "! grep -q 'stack packs' '$WORK/one-stack.log'"
"$KIT" add stack-python --project "$d" > "$WORK/two-stacks.log" 2>&1
check "adding a second stack pack warns that only the last one runs" grep -q '2 stack packs (stack-node stack-python): .* run only stack-python' "$WORK/two-stacks.log"
check "the project slug has no dash at either end" jq -e '.vars.PROJECT_SLUG == "caf"' "$d/.kit/kit.json"
"$KIT" init "$WORK/noslug" --name "日本" --repo test-owner/no-slug > /dev/null 2>&1
check "a name with no Latin letters gets the slug app" jq -e '.vars.PROJECT_SLUG == "app"' "$WORK/noslug/.kit/kit.json"

echo "▶ after release"
d="$WORK/afterrel"
"$KIT" init "$d" --name "After Release" --repo test-owner/after-release --packs cicd-actions,release > /dev/null 2>&1
mk_rel() { make --no-print-directory -C "$d" "$@" 2>&1; }
deploy_unset() { local out; out="$(mk_rel deploy env=staging)" && return 1; grep -q 'DEPLOY_CMD is not set' <<<"$out"; }
check "make deploy fails with the 'not set' message" deploy_unset
deploy_no_env() { local out; out="$(mk_rel deploy DEPLOY_CMD='echo should-not-run')" && return 1; grep -q 'usage: make deploy env=' <<<"$out" && ! grep -qx 'should-not-run' <<<"$out"; }
check "make deploy refuses to run without env=" deploy_no_env
# shellcheck disable=SC2016 # $$ and the variables are for make and the recipe's shell
check "make deploy passes the environment and version to DEPLOY_CMD" bash -c "$(declare -f mk_rel); d='$d'; mk_rel deploy env=staging version=v1.2.3 DEPLOY_CMD='echo to=\$\$DEPLOY_ENV version=\$\$DEPLOY_VERSION' | grep -qx 'to=staging version=v1.2.3'"
wf="$d/.github/workflows/deploy.yml"
check "the deploy workflow is installed" test -s "$wf"
# shellcheck disable=SC2016 # literal text of the workflow, not an expansion
check "it runs make deploy, with values passed through env" grep -q 'run: make deploy env="\$DEPLOY_ENV" version="\$DEPLOY_REF"' "$wf"
check "it is off until DEPLOY_ENABLED is set" grep -q "vars.DEPLOY_ENABLED == 'true'" "$wf"
check "it has an environment (the approval gate)" grep -qE '^    environment: ' "$wf"
check "it starts on release tags only" grep -q 'tags: \["v\[0-9\]+.\[0-9\]+.\[0-9\]+"\]' "$wf"
if command -v python3 >/dev/null 2>&1 && python3 -c 'import yaml' 2>/dev/null; then
  check "the deploy workflow is valid YAML" python3 -c "import yaml,sys; yaml.safe_load(open(sys.argv[1]))" "$wf"
fi
no_vendor() { ! grep -qiE 'aws|azure|gcp|google cloud|heroku|vercel|netlify|railway|fly\.io|render\.com|kubernetes|kubectl|docker|sentry|datadog|pagerduty|grafana|new relic' "$wf" "$d/docs/release/OBSERVABILITY_CHECKLIST.md" "$d/docs/release/INCIDENT_REVIEW_TEMPLATE.md" "$d/.github/ISSUE_TEMPLATE/incident.md"; }
check "no vendor is named in the deploy, observability or incident files" no_vendor
for f in docs/release/OBSERVABILITY_CHECKLIST.md docs/release/INCIDENT_REVIEW_TEMPLATE.md .github/ISSUE_TEMPLATE/incident.md; do
  check "release installs $f" test -s "$d/$f"
done
check "the checklist has its four questions" bash -c "[ \"\$(grep -cE '^\| [1-4] \| \*\*(Structured logs|Error tracking|Health endpoint|Alert owner)\.' '$d/docs/release/OBSERVABILITY_CHECKLIST.md')\" = 4 ]"
check "/pre-release-audit checks observability" grep -q '^## 11 — Observability' "$d/.claude/commands/pre-release-audit.md"
check "the runbook links the incident and review templates" bash -c "grep -q 'INCIDENT_REVIEW_TEMPLATE.md' '$d/docs/release/RELEASE_RUNBOOK.md' && grep -q 'Incident\*\* template' '$d/docs/release/RELEASE_RUNBOOK.md'"
echo "| 1 | filled in by the project |" >> "$d/docs/release/OBSERVABILITY_CHECKLIST.md"
"$KIT" update --project "$d" > /dev/null 2>&1
check "update keeps the project's checklist" grep -q 'filled in by the project' "$d/docs/release/OBSERVABILITY_CHECKLIST.md"

echo "▶ README quick start"
# The command a new user copies must give a working project, so the pack list is read from the README.
readme_packs="$(grep -oE -- '--packs [a-z0-9,-]+' "$ROOT/README.md" | head -1 | cut -d' ' -f2)"
check "the README quick start names a pack list" test -n "$readme_packs"
readme_packs_exist() { local p; for p in ${readme_packs//,/ }; do [[ -f "$ROOT/packs/$p/pack.json" ]] || return 1; done; }
check "every pack in it exists" readme_packs_exist
check "it includes a stack pack" grep -qE '(^|,)stack-' <<<"$readme_packs"
check "it shows --owner" grep -q -- '--repo me/my-app --owner me' "$ROOT/README.md"
d="$WORK/quickstart"
check "kit init with the README's pack list" "$KIT" init "$d" --name "My App" --repo me/my-app --owner me --packs "$readme_packs"
for t in check test e2e; do
  check "make $t passes in that project" make --no-print-directory -C "$d" "$t"
done
check "its CODEOWNERS has the owner" grep -qx '\* @me' "$d/.github/CODEOWNERS"

echo "▶ commit-msg hook"
d="$WORK/commitmsg"
"$KIT" init "$d" --name "Commit Msg" --repo test-owner/commit-msg --packs core > /dev/null 2>&1
(cd "$d" && git add -A && git commit -qm "chore: install dev-kit" && git checkout -q -b feature/1-messages)
commit_with() { (cd "$d" && git commit -q --allow-empty -m "$1") > /dev/null 2>&1; }
for m in "feat: add the order form" "fix(api): refuse an empty order" "refactor!: drop the old client" \
         "docs(readme): how to run it" "ci: cache the toolchain" "Merge branch 'main' into feature/1-messages" \
         "Revert \"feat: add the order form\"" "fixup! feat: add the order form" "squash! fix(api): refuse an empty order"; do
  check "accepted: $m" commit_with "$m"
done
for m in "stuff" "Added the order form" "feature: add the order form" "fix:no space after the colon" "fix: " "FIX: shouting"; do
  refused() { ! commit_with "$m"; }
  check "refused: '$m'" refused
done
check "the refusal shows the format and the types" bash -c "cd '$d' && git commit --allow-empty -m 'stuff' 2>&1 | grep -q 'Format:  <type>' "
printf 'feat: from an editor\n\n# Please enter the commit message. Lines starting with # are ignored.\n' > "$WORK/msg-ok"
printf '\n# a comment first\nstuff from an editor\n' > "$WORK/msg-bad"
check "comment and blank lines before the subject are skipped" bash -c "cd '$d' && .githooks/commit-msg '$WORK/msg-ok'"
editor_bad() { ! (cd "$d" && .githooks/commit-msg "$WORK/msg-bad") > /dev/null 2>&1; }
check "and a bad subject after them is still refused" editor_bad
mkdir -p "$d/.githooks/commit-msg.d"
# shellcheck disable=SC2016 # $1 belongs to the hook being written, not to this script
printf '#!/bin/sh\ngrep -q "Refs #" "$1" || { echo "no issue reference"; exit 1; }\n' > "$d/.githooks/commit-msg.d/10-refs"; chmod +x "$d/.githooks/commit-msg.d/10-refs"
pack_hook_refuses() { ! commit_with "feat: no reference"; }
check "a pack hook in commit-msg.d can refuse" pack_hook_refuses
check "and is given the message file" commit_with "feat: with a reference

Refs #1"
hook_types="$(sed -n 's/^TYPES="\(.*\)"$/\1/p' "$ROOT/packs/core/files/.githooks/commit-msg")"
# shellcheck disable=SC2016 # backticks are Markdown in the file being read
doc_types="$(grep -A3 '^- \*\*Conventional commits:\*\*' "$ROOT/packs/core/instructions.md" | grep -oE '`[a-z]+`' | tr -d '`' | grep -vE '^(fixup)$' | tr '\n' ' ' | sed 's/ $//')"
check "the hook's types are the ones the instructions list" test "$hook_types" = "$doc_types"
changelog_types="$(grep -oE 'for t in [a-z ]+;' "$ROOT/packs/release/files/make/release.mk" | sed 's/^for t in //; s/;$//')"
check "and the ones the release changelog groups by" test "$hook_types" = "$changelog_types"

echo "▶ changelog"
# Each version is one step from the one below it. An entry that overwrites the previous heading
# leaves a gap, and so fails here.
changelog_problems() { # changelog_problems <file> <version> — prints what is wrong, nothing when fine
  awk -v want="$2" '
    /^## \[/ {
      v = $2; gsub(/[][]/, "", v); split(v, a, "."); n++
      if (n == 1 && v != want) print "the top heading is " v ", VERSION is " want
      if ($4 !~ /^(unreleased|[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])$/) print v " has no date and is not marked unreleased"
      if ($4 == "unreleased" && dated) print v " is unreleased below a dated version"
      if ($4 != "unreleased") dated = 1
      if (n > 1 && !((p[1] == a[1] && p[2] == a[2] && p[3] == a[3] + 1) ||
                     (p[1] == a[1] && p[2] == a[2] + 1 && p[3] == 0) ||
                     (p[1] == a[1] + 1 && p[2] == 0 && p[3] == 0))) print "a heading is missing between " last " and " v
      last = v; split(v, p, ".")
    }
    END { if (!n) print "no version headings" }' "$1"
}
problems="$(changelog_problems "$ROOT/CHANGELOG.md" "$(cat "$ROOT/VERSION")")"
if [[ -z "$problems" ]]; then ok "a heading for every version, VERSION on top"; else bad "CHANGELOG.md:"; echo "$problems"; fi
printf '## [0.3.0] — unreleased\n## [0.1.0] — 2026-01-01\n' > "$WORK/changelog.md"
check "a missing heading is reported" test "$(changelog_problems "$WORK/changelog.md" 0.3.0)" = "a heading is missing between 0.3.0 and 0.1.0"
check "a top heading that is not VERSION is reported" test -n "$(changelog_problems "$WORK/changelog.md" 0.4.0)"

echo "▶ privacy scan"
scan_paths=("$ROOT/packs" "$ROOT/docs" "$ROOT/README.md" "$ROOT/bin" "$ROOT/catalog" "$ROOT/plugins" "$ROOT/tools" "$ROOT/.claude-plugin" "$ROOT/.github" "$ROOT/CONTRIBUTING.md" "$ROOT/CLAUDE.md")
emails="$(grep -rnoIE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "${scan_paths[@]}" \
  | grep -vE '@(example\.(com|org)|anthropic\.com|users\.noreply\.github\.com)' || true)"
if [[ -z "$emails" ]]; then ok "no real email addresses"; else bad "email addresses found:"; echo "$emails"; fi
ids="$(grep -rnoIE 'PVT(SSF)?_[A-Za-z0-9_-]{8,}' "${scan_paths[@]}" || true)"
if [[ -z "$ids" ]]; then ok "no GitHub Project node IDs"; else bad "project IDs found:"; echo "$ids"; fi
# Extra private terms (product names, hostnames …) can be listed one per line in a
# git-ignored .privacy-terms file; CI can provide it from a secret.
if [[ -f "$ROOT/.privacy-terms" ]]; then
  hits="$(grep -rniIF -f "$ROOT/.privacy-terms" "${scan_paths[@]}" || true)"
  if [[ -z "$hits" ]]; then ok "no private terms (.privacy-terms)"; else bad "private terms found:"; echo "$hits"; fi
fi

echo ""
echo "passed: $pass   failed: $fail"
((fail == 0))
