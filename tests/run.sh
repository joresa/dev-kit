#!/usr/bin/env bash
# dev-kit self-tests. Run: tests/run.sh   (CI runs the same script)
#
#  1. shellcheck on every shell script (skipped locally if shellcheck is missing)
#  2. every pack's own node:test suites
#  3. install matrix: each pack alone + everything together, then:
#       no unrendered {{PLACEHOLDERS}}, the three instruction files identical,
#       .claude/settings.json valid, `make help` works, .kit/kit.json lists the packs
#  4. update semantics: a no-op update changes nothing; a locally edited kit file is kept
#     and the new version is written as <file>.kit-new; project text in CLAUDE.md survives
#  5. `kit add` pulls in dependencies
#  6. AI setup: Copilot mirrors, `kit skills` from a local source repo, `kit mcp`, catalogs
#  7. Claude Code plugin marketplace is valid and up to date with the packs
#  8. pre-push hook: bootstrap push of the default branch allowed once, refused afterwards
#  9. day-one steps: printed by init, written to docs/FIRST_STEPS.md, pack-scoped, tracked by doctor;
#     `make help` groups targets by pack
# 10. privacy scan: no email addresses, GitHub Project IDs or private terms in shipped content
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
  { echo "$KIT"; echo "$ROOT/tests/run.sh"
    find "$ROOT/packs" "$ROOT/tools" -type f \( -name '*.sh' -o -path '*/.githooks/*' \) ; } | sort -u)
if command -v shellcheck >/dev/null 2>&1; then
  for f in "${shells[@]}"; do
    if out="$(shellcheck -x "$f" 2>&1)"; then ok "shellcheck ${f#"$ROOT"/}"
    else bad "shellcheck ${f#"$ROOT"/}"; printf '%s\n' "$out" | sed 's/^/      /'; fi
  done
else
  echo "  (shellcheck not installed — syntax check only)"
  for f in "${shells[@]}"; do
    if head -1 "$f" | grep -q bash; then check "bash -n ${f#"$ROOT"/}" bash -n "$f"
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
  local n_src n_out
  n_src="$( { find "$d/.claude/agents" -name '*.md' 2>/dev/null || true; } | wc -l | tr -d ' ')"
  n_out="$( { find "$d/.github/agents" -name '*.agent.md' 2>/dev/null || true; } | wc -l | tr -d ' ')"
  check "$label: every agent has a Copilot copy ($n_src)" test "$n_src" = "$n_out"
  local f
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

echo "▶ update semantics"
(
  cd "$d"
  git add -A && git commit -qm "initial"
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
"$KIT" add workflow --project "$d" > /dev/null 2>&1
check "adding workflow adds its steps" grep -q 'make board-setup' "$d/docs/FIRST_STEPS.md"
doctor_out() { "$KIT" doctor --project "$d" 2>&1 || true; }
check "doctor: commit step open before the first commit" bash -c "$(declare -f doctor_out); d='$d'; KIT='$KIT'; doctor_out | grep -q '☐ Commit the installed files'"
git -C "$d" add -A && git -C "$d" commit -qm "initial"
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
    check "plugins/ is up to date with the packs (tools/build-plugins.sh)" diff -r "$ROOT/plugins" "$out"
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

echo "▶ privacy scan"
scan_paths=("$ROOT/packs" "$ROOT/docs" "$ROOT/README.md" "$ROOT/bin" "$ROOT/catalog" "$ROOT/plugins" "$ROOT/tools" "$ROOT/.claude-plugin")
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
