---
description: Audit a release candidate across 11 dimensions (security, tests, docs, issues, CI, dependencies, migrations, smoke test, accessibility, config, observability) and return a GO / NO-GO verdict. Usage: /pre-release-audit <version> — e.g. /pre-release-audit v1.2.0
---

Run a pre-release audit of {{PROJECT_NAME}} for version: $ARGUMENTS

## Instructions

- Version: from `$ARGUMENTS` (`v1.2.0` or `1.2.0`). If empty, read it from the root manifest
  (`package.json`, `pyproject.toml`, `Cargo.toml` or `VERSION`) and say so in the report header.
- Run on the `release/vX.Y.Z` branch head. If you are elsewhere, say so — the verdict then covers
  what you audited, not the release.
- Work through **every** dimension in order, even after a FAIL. For each, run the commands, judge
  against the criteria, and record **✅ PASS**, **⚠️ WARN** or **❌ FAIL** with evidence (command +
  the lines that matter).
- Commands below are stack-neutral. Where a dimension depends on the stack, run the line for each
  manifest that exists and skip the rest, naming what you skipped.
- **Report only.** Do not fix findings, create tags, push, or publish anything.

Set these once; the commands below use them:

```bash
V=1.2.0                                                # the version, without the leading v
LAST_TAG=$(git describe --tags --abbrev=0 2>/dev/null) # comparison base
```

With no earlier tag, use the root commit (`git rev-list --max-parents=0 HEAD`) and say so.

---

## 1 — Security

```bash
git ls-files | grep -E '(^|/)\.env($|\.)' | grep -v '\.env\.example$'     # tracked env files
git diff "$LAST_TAG"..HEAD | grep -E '^\+' | grep -inE '(password|secret|api[_-]?key|token|private[_-]?key)\s*[:=]\s*["'\''][^"'\'' ]{8,}' | head -20
gh run list --repo {{GITHUB_REPO}} --workflow security.yml --branch "release/v$V" --limit 3   # if the cicd-actions pack is installed
```

- ✅ No tracked env files, no credential-shaped literals added since the last tag, latest secret
  scan + SAST on the release head green.
- ❌ Any tracked secret or a red secret scan. ⚠️ SAST findings that were triaged as false positives.

## 2 — QA / tests

```bash
make check && make test
make qa-docs-check                     # if the testing pack is installed
git diff "$LAST_TAG"..HEAD | grep -E '^\+' | grep -nE '\b(it|test|describe)\.(skip|only)\b|\bx(it|test|describe)\(|@pytest\.mark\.skip|#\[ignore\]|t\.Skip\(' | head -20
```

- ✅ `make check` and `make test` pass; QA docs guard green; no new skipped or focused tests.
- ❌ Any failure, or a `.only`/focused test. ⚠️ New skips that each link an open issue; a module
  whose behaviour changed since the last tag with no module-doc change.

## 3 — Docs

```bash
git diff --stat "$LAST_TAG"..HEAD -- README.md docs/ CHANGELOG.md
grep -n "## \[$V\]\|## \[Unreleased\]" CHANGELOG.md
```

- ✅ `CHANGELOG.md` has a section for this version; README and docs touched where behaviour or
  setup changed; the draft GitHub Release has an external **and** an internal section.
- ⚠️ Docs plausibly stale for a changed area. ❌ No changelog entry or no internal notes.

## 4 — Open issues / milestone

```bash
gh issue list --repo {{GITHUB_REPO}} --state open --label blocker --limit 50
gh issue list --repo {{GITHUB_REPO}} --state open --milestone "v$V" --limit 100
```

- ✅ No open `blocker`; milestone issues closed or explicitly moved.
- ❌ An open blocker / critical bug in scope. ⚠️ Milestone issues still open (list them).

## 5 — CI on the release head

```bash
SHA=$(git rev-parse HEAD)
gh run list --repo {{GITHUB_REPO}} --commit "$SHA" --limit 20
```

- ✅ Every workflow run for **this SHA** succeeded (a green run on another SHA does not count).
- ❌ Any failed run on this SHA, or no run at all. Distinguish "checks failed" from "the run could
  not start" (billing, minutes, runner outage) — the latter is still not evidence, so it is a
  FAIL until a run completes. ⚠️ A job deliberately switched off by a repo variable (name it).

## 6 — Dependencies

```bash
[ -f package-lock.json ] && npm audit --audit-level=high
{ [ -f requirements.txt ] || [ -f pyproject.toml ]; } && pip-audit
[ -f Cargo.lock ] && cargo audit
[ -f go.mod ] && govulncheck ./...
```

- ✅ No high/critical advisories in runtime dependencies; licences compatible with the project's.
- ❌ An unaccepted high/critical advisory. ⚠️ Advisories with a recorded, dated exception; tools
  not installed (say which).

## 7 — Migrations + ops ledger

```bash
git diff --name-only "$LAST_TAG"..HEAD | grep -iE 'migrat' | head -50
make release-pending
```

- ✅ Every new migration is listed in the internal notes with its rollback path ("forward-fix only"
  if destructive); every Pending row of `docs/release/RELEASE_OPS_LEDGER.md` is copied into the
  internal notes' **Operator steps**.
- ❌ A migration not in the notes; a Pending row missing from the notes; a destructive change
  (drop/rename/type change) without an expand-contract plan.

## 8 — Smoke test (human)

Cannot be automated. Present this checklist; it is ⚠️ WARN until a human confirms each line in
the conversation:

- [ ] Staging runs the release head (SHA matches) and its health check is green
- [ ] Sign-in and the critical user path work end to end
- [ ] Every new feature in this release is reachable and works
- [ ] No new errors in the staging logs for the flows above
- [ ] Operator steps from the internal notes ran on staging (ledger status filled)

## 9 — Accessibility

```bash
git diff "$LAST_TAG"..HEAD | grep -E '^\+' | grep -nE 'outline:\s*(none|0)|focus(-visible)?[^{]*\{[^}]*outline:\s*none' | head
git diff "$LAST_TAG"..HEAD | grep -E '^\+' | grep -nE '<(div|span)[^>]*onClick' | head
git diff "$LAST_TAG"..HEAD | grep -E '^\+' | grep -E '<img' | grep -v 'alt=' | head
```

- ✅ No removed focus indicators, no clickable `div`/`span`, images have `alt`, icon-only buttons
  have an accessible name, changed UI was checked against WCAG 2.1 AA.
- ❌ A removed focus indicator or a non-semantic interactive element. ⚠️ Changed UI with no
  recorded accessibility check. (No UI in this project → ✅ with "not applicable".)

## 10 — Config / environment

```bash
scripts/kit/release-bump.sh --check "$V"
git diff "$LAST_TAG"..HEAD --stat -- .env.example
```

- ✅ Every manifest holds `$V`; every variable added since the last tag is in `.env.example` and
  its value change is in the internal notes; no secret in a public-prefixed (client-bundled) var.
- ❌ Version mismatch; a new variable missing from `.env.example`. ⚠️ A variable whose
  production value is not yet set (list it, with its ledger row).

---

## 11 — Observability

```bash
cat docs/release/OBSERVABILITY_CHECKLIST.md
git diff "$LAST_TAG"..HEAD --stat -- docs/release/OBSERVABILITY_CHECKLIST.md
```

Read the four rows (structured logs, error tracking, health endpoint, alert owner) and check each
"Here" entry against the code and configuration: the entry must name something that exists.

- ✅ Every row is filled in, has an owner, and matches what the repository shows (the health
  endpoint exists and is the one staging and production are checked with; errors are reported
  with the release version).
- ⚠️ A row is empty or still "TODO"; a row could not be verified from the repository (say what a
  human must confirm); this release changes logging, error handling, the health check or alerting
  and the checklist was not updated.
- ❌ The health check named in the checklist does not exist or fails on staging; this release
  removes error reporting or the health endpoint without a replacement.

---

## Output

```markdown
## Pre-release audit — vX.Y.Z
**Date:** <today> · **Branch:** <branch> @ <sha7> · **Last tag:** <tag>

| # | Dimension | Verdict | Evidence / blocking items |
|---|---|---|---|
| 1 | Security | ✅/⚠️/❌ | … |
| 2 | QA / tests | | |
| 3 | Docs | | |
| 4 | Open issues / milestone | | |
| 5 | CI on release head | | |
| 6 | Dependencies | | |
| 7 | Migrations + ops ledger | | |
| 8 | Smoke test (human) | | |
| 9 | Accessibility | | |
| 10 | Config / environment | | |
| 11 | Observability | | |

### ❌ Blocking (must fix before tagging)
<each FAIL with file/line and the fix — or "None">

### ⚠️ Warnings (release owner must accept each)
<each WARN — or "None">

## Verdict: GO / NO-GO
```

## Rules

- A single ❌ makes the verdict **NO-GO**.
- ⚠️ does not block, but the release owner accepts each one explicitly (in the tracking issue).
- Dimension 8 is never better than ⚠️ until a human confirms it.
- Post the report on the release tracking issue: `gh issue comment <N> --repo {{GITHUB_REPO}} --body-file <file>`
  (write the file in a scratch directory outside the working tree).
