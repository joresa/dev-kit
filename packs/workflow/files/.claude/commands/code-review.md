---
description: Review the current branch diff for correctness, the project's own CLAUDE.md rules, security, tests, SOLID and reuse; severities CRITICAL/HIGH/MEDIUM/LOW. Usage: /code-review [--comment] [--fix] [--since <sha>] [low|medium|high|max]
---

Run a code review of the current branch diff for {{PROJECT_NAME}}.

## Instructions

### 1. Parse `$ARGUMENTS`
- `--comment` → post the findings as **one** review on the branch's open PR (step 5)
- `--fix` → after reporting, apply safe mechanical fixes (step 6)
- `--since <sha>` → delta review: only `git diff <sha>..HEAD` plus the files those commits touched,
  and verify each earlier finding is fixed (used by `/ship-issue` rounds 2+)
- Effort: `low` (high-confidence CRITICAL/HIGH only) · `medium` (default) · `high` / `max` (every
  dimension, uncertain findings marked with their confidence)

### 2. Gather the diff
```bash
git fetch origin --quiet
git diff origin/{{DEFAULT_BRANCH}}...HEAD --stat
git diff origin/{{DEFAULT_BRANCH}}...HEAD
git log origin/{{DEFAULT_BRANCH}}..HEAD --oneline
```
The base is `origin/{{DEFAULT_BRANCH}}`, never the local branch (it may be stale). The **three-dot**
diff compares against the merge-base, so it holds only this branch's changes even when the default
branch has moved on. Read changed files in full when a finding needs context.

### 3. Load the project's rules
Read `CLAUDE.md` — especially the project section (architecture, business rules, "what not to do")
and the rules of every installed pack — **and each file it names for the kind of change in the diff**
(tests, workflow files, migrations, UI, a release): those rules count the same. **A violation of an explicit project rule is at least HIGH**;
a violation of a rule marked as a hard constraint is CRITICAL. Also read the issue
(`gh issue view <N> --repo {{GITHUB_REPO}} --comments`, number from the branch name) to check the
diff against its acceptance criteria, the architect's required changes and — when the issue had a
Design stage (`needs-design`) — the **accepted mockup** (the `Decision:` line of the
`## 🏷️ UI Designer — Design` comment, or the Accepted entry on the hub's area page).

### 4. Run every check below, then write the report

---

## CRITICAL — must fix before merge
- **C1 Correctness:** logic that produces wrong results, unhandled error paths that corrupt state,
  race conditions, off-by-one on counts, dates and limits, rounding errors, broken behaviour vs. the acceptance criteria.
- **C2 Data scoping:** a read or write of user-owned data not scoped to the caller; ownership not
  verified before update/delete; lookup by id alone where scoping is required.
- **C3 Integrity:** multi-step writes that must succeed together but are not atomic; destructive
  migrations without an expand–contract plan; sentinel defaults (`0`, `""`) where null is meant.
- **C4 Security:** injection (SQL/command/template), missing authentication/authorisation on a new
  entry point, secrets in code or logs, sensitive fields in responses, unsafe deserialisation, XSS.
  → also run `/security-review` for a full audit.
- **C5 Hard-constraint project rules** from `CLAUDE.md`.

## HIGH — should fix before merge
- **H1 Project rules:** any other explicit rule in `CLAUDE.md` or a file it names (layering, contracts, naming, required registrations).
- **H2 Tests:** acceptance criteria or changed behaviour without a test; tests that cannot fail
  (no assertion, everything mocked, `skip`/`only` left in); a deleted or weakened test without reason.
- **H3 Single responsibility:** a function/component doing fetching + logic + presentation, or more
  than one domain operation; transport code holding business logic.
- **H4 Open/closed & duplication:** behaviour added by growing `if type == …` chains instead of
  extending; logic duplicated where an existing helper/component does the job (name it).
- **H5 Interface segregation & dependency inversion:** a unit receiving a whole request/context
  object when it needs two fields; new instances of a shared client/singleton instead of the
  project's one; concrete dependencies where the project uses an abstraction.
- **H6 Input validation** missing at a boundary (API, CLI, queue, file import).
- **H7 Accessibility** (UI changes): non-semantic interactive elements, removed focus indicators,
  missing labels/alt text, colour as the only signal.
- **H10 Accepted design** (issues with a Design stage): the UI deviates from the accepted mockup —
  layout, a missing state (hover, focus, disabled, loading, empty, error), a breakpoint, dark mode —
  without an owner note on the issue approving the deviation.
- **H8 Contracts & config:** breaking API change without approval; new env var without
  `.env.example`; a secret in client-side config; operator step missing from `## Operator actions`.
- **H9 QA docs** (when the testing pack is installed): a scenario changed without its QA module doc.

## MEDIUM — consider before merge
- **M1 Substitutability:** implementations that reject inputs their interface accepts.
- **M2 Quality:** loose types (`any`-style escapes), magic numbers/strings, nesting deeper than 3,
  commented-out code, side effects in pure code, unclear names.
- **M3 Reuse:** helpers that could be generic, components that fetch instead of taking props.
- **M4 Performance:** N+1 queries, unbounded lists, work inside hot loops, missing pagination.
- **M5 Error handling & observability:** swallowed errors, errors without context, logs leaking data.

## LOW — nits
- Naming, formatting the formatter does not catch, comment typos, small readability wins.

---

## Output format

```markdown
## 🔍 Code Review — <branch> (<round k / full | delta since <sha7>>)

> Effort: <level> · <N> files changed · base `origin/{{DEFAULT_BRANCH}}`

### 🔴 CRITICAL
| # | Check | File:Line | Issue | Fix |
|---|---|---|---|---|

### 🟠 HIGH
| # | Check | File:Line | Issue | Fix |
|---|---|---|---|---|

### 🟡 MEDIUM
| # | Check | File:Line | Issue | Fix |
|---|---|---|---|---|

### ⚪ LOW
- <file:line — nit>

### ✅ Passed
- <dimension checked and clean — e.g. "data scoping: every new query scoped to the caller">

### Earlier findings (delta rounds)
| Finding | Status |
|---|---|
| R1-H2 | fixed in `<sha7>` / still open / answered as non-issue |

### Verdict
**Safe to merge / Needs fixes / Blocked — critical issues found**
<1–2 sentences: overall quality and the most important action>
```

### 5. `--comment`: post ONE review on the PR
```bash
PR=$(gh pr view --repo {{GITHUB_REPO}} --json number -q .number)
HEAD_SHA=$(git rev-parse HEAD)   # must equal: gh pr view "$PR" --repo {{GITHUB_REPO}} --json headRefOid -q .headRefOid
# <scratch>/review.json (outside the worktree):
# {"commit_id":"<HEAD_SHA>","event":"COMMENT",
#  "body":"## /ship-issue review — round <k>\n<summary, verdict, findings on lines outside the diff>",
#  "comments":[{"path":"<file>","line":<n>,"side":"RIGHT","body":"**HIGH** H2 — <finding>\n\nFix: <fix>"}]}
gh api repos/{{GITHUB_REPO}}/pulls/"$PR"/reviews --method POST --input <scratch>/review.json
```
- Inline comments only on lines that are part of the diff (others make the call fail with 422) —
  everything else goes in `body`.
- `event` is always `COMMENT` (an agent never approves or requests changes on its own).
- One review per round; never post the same finding twice.

### 6. `--fix`
Apply only safe, local, mechanical fixes (a missing `.env.example` entry, a magic string → constant,
a loose type → a precise one, a removed debug log), commit them separately, and list them. Never
auto-fix architectural restructuring or behaviour — report those.

## Rules
- Every finding has a file and line (or says why not) and a concrete fix.
- `low`: CRITICAL + HIGH with high confidence only. `medium`: CRITICAL + HIGH fully, MEDIUM only for
  clear violations. `high`/`max`: everything, uncertain findings labelled.
- Review the diff, not the whole codebase; pre-existing problems outside it go in a follow-up note.
- Never run destructive commands to prove a finding.
- Architecture findings that need broad restructuring → flag for the solutions architect.
