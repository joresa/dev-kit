## Workflow — issue lifecycle, branches, PRs (workflow pack)

```
Backlog → Refinement → Design → Arch Review → QA Scenarios → Ready for Dev → In Progress → QA in Progress → Manual QA → Done
```

Stage owners, lanes, the Design stage, the stage-comment format, cleanup and GitHub API etiquette:
**`docs/workflow/LIFECYCLE.md`. Read it before you triage an issue, run a stage or move a card.**

- **Agents move an issue up to `Manual QA` only. Only a human sets `Done`.** An issue leaves `Design`
  only once the owner's pick is recorded; the accepted mockup is then part of the spec.
- Stages of one issue run **one at a time**, and each ends with a stage comment. Move the card with
  `make board-status issue=<N> status="<Status>"`; never write a project, field or option ID into a file.
- **Full lifecycle is the default lane**; `/new-issue` records the lane, and a lighter one must be
  justified. If the work turns out bigger than triaged, say so on the issue and move it to `Refinement`.
- Before starting an issue, confirm it is `Ready for Dev` (or its lane allows starting). **One issue =
  one worktree:** `make worktree name=<N>-<slug> [type=fix]`. Sub-issues are commits on the parent's
  branch, never separate PRs.
- **WCAG 2.1 AA is the floor for every UI change and mockup:** read `.claude/rules/accessibility.md`
  first. A frontend PR states how each rule was checked.

### Pull requests

- Body says `Closes #<N>` (never `References #N`), and `## Operator actions` lists every step a
  deploy does not do by itself (env var, seed run, data check, manual decision) — or `None`.
- Open as a **draft**; mark ready only when CI is green and every review thread has a reply: the
  fixing commit SHA, or the concrete reason it is a non-issue.
- **Merge-ready** = every CI check on the **PR head SHA** is green (`gh pr checks <PR>`). With no CI,
  quote `make check && make test && make e2e` run at that SHA. An older green run is not evidence.
- Squash-merge; never bypass branch protection (`--admin`); never push to a branch after it merged.
  Run `make repo-setup` (a dry run) freely, and ask before `apply=1`.
- After a merge: `make board-sync-apply` and `make worktree-sync-apply`.

### Commands and agents

- `/new-issue` triage and create · `/ship-issue <N>` one issue end to end · `/code-review` ·
  `/security-review` · `/write-pr` · `/dev-summary` · `/sprint-plan` · `/new-command`
- Agents: business-analyst, product-owner, ui-designer (never picks), solutions-architect, developer,
  orchestrator (several issues at once). What each does: `docs/workflow/LIFECYCLE.md`.
