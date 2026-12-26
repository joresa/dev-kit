# Issue lifecycle — how work moves in {{PROJECT_NAME}}

> Managed by dev-kit (workflow pack). `CLAUDE.md` holds the rules that apply to every
> change; the rules for each stage are here, and are just as binding.

Every change starts as a GitHub issue and ends as a merged pull request that a human has verified.
In between, the issue's card moves across the project board. Each column has one owner, so it is
always clear who acts next — a person or an AI agent playing that role.

```mermaid
flowchart LR
    B[Backlog] --> R[Refinement]
    R -- needs-design --> G[Design<br/>owner picks a mockup]
    R -- no UI surface --> A[Arch Review]
    G -- full lifecycle --> A
    G -- fast-track --> Q
    A --> Q[QA Scenarios]
    Q --> D[Ready for Dev]
    D --> P[In Progress]
    P --> V[QA in Progress]
    V --> M[Manual QA]
    M --> X[Done]

    A -. needs revision .-> R
    Q -. scope bigger than triaged .-> R

    T{Triage}:::triage
    T -- full lifecycle --> R
    T -- fast-track --> Q
    T -- fast-track layout tweak --> G
    T -- express --> D

    classDef triage fill:#fff4cc,stroke:#c9a400;
    classDef human fill:#e6f4ea,stroke:#2e7d32;
    class G,M,X human;
```

## Who does what

| Column | Owner | Leaves the column when |
|---|---|---|
| **Backlog** | anyone | `/new-issue` triages it into a lane |
| **Refinement** | business analyst + product owner | both have posted their stage comment (spec; stories, priority, scope) → `Design` if `needs-design`, else `Arch Review` |
| **Design** | UI designer proposes, **the owner picks** | the owner's pick is recorded (→ Arch Review, or QA Scenarios for a fast-track tweak) |
| **Arch Review** | solutions architect | the design is approved (→ QA Scenarios) or sent back (→ Refinement); ADR written if significant |
| **QA Scenarios** | QA engineer (testing pack) — otherwise the developer | every acceptance criterion and edge case has a scenario |
| **Ready for Dev** | — | a developer starts it in its own worktree |
| **In Progress** | developer | a draft PR is open with tests |
| **QA in Progress** | reviewer + CI (+ QA engineer) | review threads answered, every CI check green on the PR head SHA, PR merged |
| **Manual QA** | a human | the human has verified the merged change |
| **Done** | a human — **only a human** | — |

Agents move cards up to **Manual QA** only, and out of **Design** only after the owner's pick. `make board-sync-apply` moves merged (closed-as-completed)
issues there automatically, because `Closes #N` closes an issue but never moves its card.

- Stages of one issue run **one at a time**: each reads the previous stage's comment.
- Move a card with `make board-status issue=<N> status="<Status>"`. Statuses are resolved **by name**
  at run time; never write a project, field or option ID into a file.

## Lanes

Triage starts with an assessment — what is being asked, and for a bug the root cause or best
hypothesis — written into the issue under `## Triage Assessment`. The lane follows from it:

**Full lifecycle is the default**; a lighter lane must be justified against these criteria, never
assumed.

| Lane | Skips | Use when (all must hold) |
|---|---|---|
| **Full** (default) | nothing | any feature, data-model/migration change, security or breaking change, size L/XL, several modules, unclear scope |
| **Fast-track** | Refinement, Arch Review | small bug fix or UI tweak, cause clear, one module, size S/M, no data-model, migration or security surface. A feature is never fast-tracked |
| **Fast-track, layout tweak** | Refinement, Arch Review — but starts at Design (one mockup) | as fast-track, and the change alters layout, structure or interaction (not only copy, colour or a spacing token) |
| **Express** | every agent stage and QA | nothing in the running app changes: docs, CI/tooling, agent commands. Refused for anything touching the data model, migrations, auth, an API contract or UI behaviour |

QA stages are skipped only in the express lane (nothing to test).

## Design stage

The Design stage gives UI work a mockup the owner approves **before** anyone designs the
implementation or writes code — changing a picture is cheaper than changing a merged screen.

- **When:** only for issues labelled `needs-design`, set at triage (`/new-issue`) or by the business
  analyst / product owner in Refinement when the change has a user-visible UI surface. No label → the
  card goes straight from Refinement to Arch Review. Copy-, colour- or token-only fixes and the
  express lane never get Design.
- **What:** the UI designer agent reads the design guide, the issue and the existing UI, then drafts
  self-contained HTML/SVG mockups — **2–3 options** for a full-lifecycle issue, **one** for a
  fast-track layout tweak — with every state (hover, focus, disabled, loading, empty, error), mobile
  and desktop, dark mode if the project has one, WCAG 2.1 AA, and sample data only.
- **The gate:** the designer posts a `## 🏷️ UI Designer — Design` comment with the options,
  trade-offs and a recommendation, status `Waiting on owner decision`, and **stops**. Only the owner
  picks. `make board-sync` never moves a card out of `Design`, and `make board-status` refuses to
  unless `decided=1` is passed — i.e. the pick is recorded.
- **Recording the pick:** with the hub pack installed, `/hub propose` puts the options on the area's
  design page and `/hub decide` records the pick (losing options deleted, one decision-log line).
  Without it, the owner replies on the issue and the designer writes it into the comment's
  `Decision:` line.
- **Afterwards:** the accepted mockup is part of the spec. The architect, QA, the developer and
  `/code-review` check the work against it; a deviation needs an owner note on the issue. After the
  merge `/ship-issue` runs `/hub ship` (hub pack) so the design page shows what was built.

**Escape valve:** if a fast-track or express issue turns out bigger than triaged, any agent posts a
comment in the format below explaining why and moves it back to `Refinement`.

## Gates

| Gate | Checked by |
|---|---|
| No work without an issue; branch `<type>/<issue>-<slug>` | pre-push hook (core pack) |
| No commits on `{{DEFAULT_BRANCH}}` | pre-commit hook (core pack) |
| `{{DEFAULT_BRANCH}}` changes only by pull request, with CI green; no force-push, no deletion | GitHub ruleset set by `make repo-setup` (a local hook can be skipped, the server cannot) |
| A `needs-design` issue leaves Design only with the owner's recorded pick | `make board-status` (`decided=1`), `/ship-issue` stop condition |
| The UI matches the accepted mockup, or the deviation has an owner note | `/code-review` (HIGH finding H10) |
| Tests cover every acceptance criterion | `/code-review` (HIGH finding) |
| Every review thread answered | `/ship-issue` Phase 4 |
| Every CI check green on the **PR head SHA** — or, with no CI, `make check && make test && make e2e` quoted at that SHA | `/ship-issue` Phase 5 |
| `## Operator actions` filled (or `None`) | PR template, `/write-pr`, `/code-review` |
| Scenarios recorded in the QA module doc | testing pack, when installed |

## Comment format

Every stage leaves one comment on the issue, so the issue is the complete record:

```markdown
## 🏷️ Solutions Architect — Arch Review
<content>
---
**Status:** Moving to → `QA Scenarios`
```

## Working on an issue

- `gh issue view <N> --repo {{GITHUB_REPO}} --comments` — read the body, the triage lane and every
  stage comment; confirm the status is `Ready for Dev` (or the lane allows starting) first.
- **One issue = one worktree:** `make worktree name=<N>-<slug> [type=fix]` creates
  `../{{PROJECT_SLUG}}-<N>-<slug>` on `<type>/<N>-<slug>` from fresh `origin/{{DEFAULT_BRANCH}}`.
  Sub-issues are commits on the parent's branch, never separate PRs.
- **In the PR**, only `Closes #<N>` links the issue and closes it on merge; `References #N` does not.
  Operator steps not written down at merge time get lost at release time.
- `{{DEFAULT_BRANCH}}` is protected by a ruleset created by `make repo-setup` (dry run; `apply=1` to
  make the changes). An agent runs the dry run freely and asks before `apply=1`.

## After a merge — keep the board and the disk honest

`Closes #N` closes the issue but does **not** move its card, and merged worktrees pile up. Run:

- `make board-sync-apply` — closed-as-completed issues whose card is not `Manual QA`/`Done` move to
  `Manual QA`; never `Done`; closed-as-not-planned issues are only reported (a human decides).
- `make worktree-sync-apply` — removes sibling worktrees whose newest PR is **MERGED**, whose tree is
  clean and whose HEAD equals the merged PR head. Merge state comes from `gh pr list --head <branch>
  --state all`, never `git branch -d` / `--is-ancestor` (squash merges make those lie).
- `make cleanup` / `make cleanup-apply` run every housekeeping step (dry run / apply).
- **Parent/epic cards follow their children:** an open issue listing children (GitHub sub-issues or
  `- [ ] #N` task-list lines) moves to `Manual QA` once every child is closed as completed or already
  at `Manual QA`/`Done`; it waits otherwise ("waiting on #N"). A label or title never makes a parent.

## GitHub API etiquette

- `git` for repo operations, `gh` CLI / `gh api` (REST, or one targeted GraphQL query) for GitHub —
  never GitHub MCP tools; use `--body-file` for every comment, review and PR body.
- At most **4 agents in parallel** when any touch GitHub; lifecycle stages of one issue are sequential.
- Bulk work: read all issues with one `gh issue list --json …` call, then process sequentially.
- Prefer a per-issue GraphQL query over listing a whole board.

## Commands and agents

| Command (`.claude/commands/`) | Does |
|---|---|
| `/new-issue <title> — <type> — <description>` | Triage + create the issue, labels, board card at the lane's start status |
| `/ship-issue <N> [--stop-before-ci] [--stop-before-merge]` | One issue end to end: lifecycle → worktree → PR → review → green CI → merge → cleanup |
| `/code-review [--comment] [--fix] [low\|medium\|high\|max]` | Review the branch diff (CRITICAL/HIGH/MEDIUM/LOW); `--comment` posts one PR review |
| `/security-review [scope]` | Security-focused review of the diff |
| `/write-pr` | PR title + body from the diff, with `Closes #N` and `## Operator actions` |
| `/dev-summary <N> — <what> — <PR>` | Post the dev summary on the issue, move the card |
| `/sprint-plan <sprint\|next> — <capacity>` | Prioritised sprint plan from the roadmap and backlog |
| `/new-command <name> — <purpose> — <behaviours>` | Add a project command in the same format |

| Agent (`.claude/agents/`) | Does |
|---|---|
| **business-analyst** | Refinement: the spec |
| **product-owner** | Refinement: stories, priority, `docs/planning/ROADMAP.md` |
| **ui-designer** | Design: mockups for `needs-design` issues; never picks |
| **solutions-architect** | Arch Review; ADRs in `docs/architecture/ADR-NNN-<slug>.md` |
| **developer** | Implementation and tests; stack packs may add specialised developers |
| **orchestrator** | Batch mode of `/ship-issue`: at most 2 front halves at once, one merge at a time, sync once per wave; stops for the owner |

## Worked example

1. **Triage.** `/new-issue Export tasks as CSV — feature — users want their task list in a spreadsheet`.
   It is a feature, so the lane is **full**; it adds an export button and a dialog to the task list,
   a user-visible UI surface, so it gets `needs-design`. The card starts in `Refinement`.
2. **Refinement.** The business analyst comments with the spec (columns, date format, encoding, the
   empty-export edge case, acceptance criteria, the dialog's states). The product owner adds the user
   story, priority and milestone, and puts "export as spreadsheet file" out of scope. Card → `Design`.
3. **Design.** The UI designer posts two options — A: an "Export" button in the list toolbar that
   opens a dialog with a column picker; B: an "Export CSV" item in the list's overflow menu that
   downloads at once — each with mobile/desktop, empty/loading/error states and contrast notes, and
   recommends A. The card stays in `Design`. The owner picks A; the pick is recorded (`/hub decide`,
   or the comment's `Decision:` line) and option B is deleted. Card → `Arch Review`.
4. **Arch Review.** The solutions architect checks the design against the accepted mockup and
   approves with one required change: stream the file instead of building it in memory. No new
   dependency, so no ADR. Card → `QA Scenarios`.
5. **QA Scenarios.** Scenarios are written for each criterion: export with data, empty export,
   another user's data never included. Card → `Ready for Dev`.
6. **Development.** `make worktree name=42-csv-export` creates `../{{PROJECT_SLUG}}-42-csv-export` on
   `feature/42-csv-export`. The developer implements it with tests and opens a **draft** PR whose
   body says `Closes #42` and `## Operator actions: None`. Card → `In Progress`, then `QA in Progress`.
7. **Review and CI.** `/code-review --comment` posts one review (including a check against the
   accepted mockup); each finding is fixed (reply with the
   commit SHA) or answered with a reason. Once every check is green on the PR head SHA, the PR is
   marked ready and squash-merged.
8. **After merge.** `make board-sync-apply` moves #42 to `Manual QA`; `make worktree-sync-apply`
   removes the worktree; with the hub pack, `/hub ship` moves the design to Implemented. A human checks the export on a deployed build and sets `Done`.

`/ship-issue 42` runs steps 2–8 for you, stopping whenever a human decision is needed — including
at step 3 until the owner picks; re-run it after the pick and it continues.

## Housekeeping

| Command | Does |
|---|---|
| `make repo-setup` / `make repo-setup apply=1` | shows / makes the GitHub side: creates the repository (private unless `visibility=public`), pushes the first commit, makes squash the only merge method and protects `{{DEFAULT_BRANCH}}` with a ruleset (`reviews=<n>` approvals, default 0). Changes only what differs, so it is safe to run again |
| `make board-setup` | creates the board (if none), sets the 10 statuses, creates the labels; on a board that has cards it only *adds* a missing status, keeping existing option ids when the API allows it, else tells you to add it by hand |
| `make board-status issue=42` / `… status="In Progress"` | shows / moves one card (`decided=1` to leave `Design`) |
| `make board-sync` / `make board-sync-apply` | finds / fixes cards that lag behind closed issues; epics follow their children |
| `make worktree-sync` / `make worktree-sync-apply` | finds / removes worktrees whose PR merged |
| `make cleanup` / `make cleanup-apply` | all of the above, plus other packs' housekeeping |
