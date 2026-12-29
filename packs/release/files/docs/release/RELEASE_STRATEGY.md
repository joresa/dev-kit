# {{PROJECT_NAME}} — Release Strategy

> Managed by dev-kit (`release` pack). `CLAUDE.md` holds only the rules that apply outside a
> release; the binding rules for releasing are here, and the step-by-step execution lives in [`RELEASE_RUNBOOK.md`](RELEASE_RUNBOOK.md). Project-specific facts (where
> each environment deploys from, how to health-check it) go in the **Environments** table below —
> fill it in once.

## 1. Principles

1. **Every release is reproducible** — an annotated tag on a release branch, built from a commit
   whose CI was green.
2. **Every release is audited** — `/pre-release-audit vX.Y.Z` returns GO before anything is tagged.
3. **Every release explains itself twice** — external notes for users, internal notes for the
   people who deploy and operate it, including every command they must run.
4. **Nothing irreversible is automated** — agents prepare; a human pushes tags, publishes
   releases and triggers production deploys.

## 2. Branch model

| Branch | Cut from | Purpose | Merges into |
|---|---|---|---|
| `{{DEFAULT_BRANCH}}` | — | Integration; always releasable | — |
| `feature/<issue>-<slug>`, `fix/…`, `docs/…`, `chore/…`, `refactor/…` | `{{DEFAULT_BRANCH}}` | One issue each | `{{DEFAULT_BRANCH}}` by PR |
| `release/vX.Y.Z[-rc.N]` | a green `{{DEFAULT_BRANCH}}` commit | Stabilise, bump versions, tag | `{{DEFAULT_BRANCH}}` by PR (back-merge) |
| `hotfix/<description>` | the **production tag** | Urgent production fix | `{{DEFAULT_BRANCH}}` by PR |

- Only release-blocking fixes land on a release branch; each one also reaches `{{DEFAULT_BRANCH}}`
  (by the back-merge or a cherry-pick PR).
- **Release branches are not deleted** after the back-merge. A deploy target may pin one
  (staging that deploys "the current release branch"); deleting it breaks the next deploy. If one
  was deleted, recreate it from its tag:
  `git push origin "v1.2.3^{commit}:refs/heads/release/v1.2.3"`.

## 3. Semantic versioning

`vMAJOR.MINOR.PATCH`, pre-releases `vX.Y.Z-rc.N`.

| Segment | Bump when | Example |
|---|---|---|
| MAJOR | Breaking change — API contract, data format, removed behaviour, required operator migration with no compatibility window | `v1.4.2 → v2.0.0` |
| MINOR | New, backwards-compatible feature set (end of a milestone) | `v1.4.2 → v1.5.0` |
| PATCH | Bug fixes, hotfixes, docs-only releases | `v1.4.2 → v1.4.3` |

**One version everywhere.** Every manifest that carries a version (root and workspace
`package.json`, `pyproject.toml`, `Cargo.toml`, a `VERSION` file) holds the same value before
tagging. `make release-bump version=X.Y.Z` updates them; `scripts/kit/release-bump.sh --check X.Y.Z`
verifies them and is run by `make release-tag`.

**Tags** are annotated (`git tag -a vX.Y.Z -m "Release vX.Y.Z"`; they carry author, date and message), created on the release branch
HEAD, never moved or re-used. A bad tag is superseded by the next PATCH, not rewritten.

## 4. Release notes — two audiences

Every release has both sections. Draft them in the GitHub Release (kept as a **draft** until
production is healthy) and summarise them in `CHANGELOG.md`.

```markdown
## What's in this release            ← external: users read this

### Features
- <user-visible change in plain language> (#issue)

### Fixes
- <what was broken, now works> (#issue)

### Breaking changes
- <what users must do> — or "None"

---

## Internal notes                     ← internal: whoever deploys and operates reads this

### Operator steps (exact commands, in order)
| # | Command / action | Environment | Idempotent | Source |
|---|---|---|---|---|
| 1 | `<migration command>` | staging, production | yes | PR #… |

### Migrations
- `<migration name>` — what it changes; rollback path ("forward-fix only" if destructive)

### Dev / ops work
- CI, tooling, refactors, dependency upgrades

### Deployment info
- Release head SHA · CI run · audit verdict · staging health check result
```

The **Operator steps** table is copied from the Pending rows of
[`RELEASE_OPS_LEDGER.md`](RELEASE_OPS_LEDGER.md) — never reconstructed from memory. A step is
recorded there **when its PR merges**: any PR whose `## Operator actions` section (from `/write-pr`)
is not "None" adds a row to the Pending table in the same PR. At release every Pending row is copied
into the internal notes, then moved under `## Archive — vX.Y.Z`. A release is not notes-complete
until both sections exist.

## 5. Environments

Fill this in for the project. Agents read it to know where a release goes and how to check it.

| Environment | Deploys from | How it deploys | Health check | Who may deploy |
|---|---|---|---|---|
| Staging | _e.g. the current `release/*` branch_ | _automatic on push / manual_ | _command or URL + expected result_ | _anyone / release owner_ |
| Production | _e.g. a `vX.Y.Z` tag_ | _manual_ | _command or URL + expected result_ | _release owner_ |

**Key rule:** merging to `{{DEFAULT_BRANCH}}` must not be assumed to deploy anything unless this
table says so.

## 6. Gates

| Gate | When | Blocks |
|---|---|---|
| PR checks (`make check`, `make test`, CI workflows) | every PR | merge |
| CI green on the release-branch head | before the audit | tagging |
| `/pre-release-audit vX.Y.Z` → GO (11 dimensions, each PASS / WARN / FAIL; any FAIL is NO-GO, every WARN is explicitly accepted by the release owner) | before tagging | tagging |
| Staging health check + human smoke test | after staging deploy | tagging / production |
| Production health check | after production deploy | publishing the GitHub Release |

## 7. Hotfix flow

Use only for an urgent production defect that cannot wait for the next release.

1. `git fetch --tags && git switch -c hotfix/<description> vX.Y.Z` — from the **production tag**,
   because `{{DEFAULT_BRANCH}}` may hold unreleased work.
2. Apply the minimal fix — no opportunistic changes. `make check && make test`.
3. PR to `{{DEFAULT_BRANCH}}` (title prefix `[HOTFIX]`, review still required). The merge is the
   back-merge; there is no separate step.
4. Deploy the hotfix branch (or a `release/vX.Y.Z+1` cut from it) to staging; health check green.
5. Bump to the PATCH version, annotated tag `vX.Y.(Z+1)`, deploy production, publish a short
   GitHub Release (internal notes still list any operator step).

## 8. Rollback

1. **Did the bad release include a migration?**
   `git diff --name-only <last-good-tag>..<bad-tag> -- <migrations dir>`
2. **Empty →** redeploy the previous good release (platform "redeploy previous deployment", or
   deploy the previous tag). Then revert the offending change on the branch the environment
   deploys from **and** on `{{DEFAULT_BRANCH}}`, so the fix is not lost.
3. **Non-empty → do not roll back.** Old code against a new schema fails in ways the migration's
   author never tested. Forward-fix: a corrective migration and/or code fix through the hotfix flow.
4. Open an issue for the incident with the **Incident** template (do it first when there is time:
   it holds the timeline), and write the blameless review from
   [INCIDENT_REVIEW_TEMPLATE.md](INCIDENT_REVIEW_TEMPLATE.md) once it is over.

Speed matters more than ceremony during a rollback — the release owner may act without a PR
review — but the paper trail (issue + notes) is written the same day.

## 9. Roles

| Role | Does |
|---|---|
| Release owner | Cuts the branch, runs the audit, accepts WARNs, pushes the tag, deploys |
| Product owner | Approves scope and the external notes |
| Reviewers | Review the back-merge and any hotfix PR |
| Agents | Prepare branches, bumps, audits and notes; never push tags or publish releases |

## 10. What not to do

- ❌ Tag without a GO from `/pre-release-audit`, or on a red/untriaged CI run of the release head.
- ❌ Tag from a feature branch or `{{DEFAULT_BRANCH}}` — tags come from `release/vX.Y.Z` only.
- ❌ Lightweight tags — always `git tag -a` (`make release-tag`).
- ❌ Tag with mismatched manifest versions, or forget to merge the release branch back.
- ❌ Publish the GitHub Release before the production health check is green.
- ❌ Delete a release branch a deploy target still pins; recreate it from the tag if it happened.
- ❌ Merge a PR that needs an operator step without its Release Ops Ledger row.
- ❌ Cut a hotfix from `{{DEFAULT_BRANCH}}` when it holds unreleased work.
- ❌ Roll back by redeploying an older build when the bad release included a migration.
- ❌ Push tags or release branches on the user's behalf — agents print the command; a human runs it.
