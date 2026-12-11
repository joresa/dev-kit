## Release management

Strategy: `docs/release/RELEASE_STRATEGY.md` · step-by-step: `docs/release/RELEASE_RUNBOOK.md` ·
procedure any agent can follow: `/release` (`.claude/commands/release.md`).

**Versioning — SemVer `vMAJOR.MINOR.PATCH`** (pre-releases `vX.Y.Z-rc.N`):

| Bump | When |
|------|------|
| `PATCH` | Bug fixes, hotfixes, docs-only releases |
| `MINOR` | A new feature milestone, backwards compatible |
| `MAJOR` | A breaking change (API, data format, removed behaviour) |

**Release checklist (in order — `/release vX.Y.Z` drives it and stops at each human gate):**

1. **Cut `release/vX.Y.Z`** from a `{{DEFAULT_BRANCH}}` commit whose CI is green: `make release-branch version=X.Y.Z`.
2. **Bump every manifest** on the release branch: `make release-bump version=X.Y.Z`
   (package.json incl. workspaces, pyproject.toml, Cargo.toml, `VERSION`) and commit it. All must match.
3. **Run `/pre-release-audit vX.Y.Z`** — mandatory. 11 dimensions, each PASS / WARN / FAIL; any
   FAIL is NO-GO; every WARN must be explicitly accepted by the release owner.
4. **Annotated tag from the release branch only:** `make release-tag version=X.Y.Z` (refuses a
   dirty tree, a non-release branch, mismatched manifests). A human pushes the tag.
5. **GitHub Release stays a draft** until the production health check passes.
6. **Merge the release branch back to `{{DEFAULT_BRANCH}}`** by PR so the version bump lands there.
   **Never delete a release branch** while a deploy target pins it — the next deploy breaks.

**Dual-audience release notes:** every release has an **external** section (user-visible
features and fixes, plain language) **and** an **internal** section (all dev/ops work plus the
*exact* operator commands — migrations, seeds/data scripts, env vars to add or change, manual
decisions). A release is not notes-complete until both exist.

**Release Ops Ledger** (`docs/release/RELEASE_OPS_LEDGER.md`): an operator step is recorded
**when its PR merges**, not at release time — any PR whose `## Operator actions` section (from
`/write-pr`) is not "None" adds a row to the Pending table in the same PR. At release every Pending
row is copied into the internal notes, then moved under `## Archive — vX.Y.Z`. *Why:* steps
reconstructed from memory at release time get missed.

**Hotfix:** cut `hotfix/<description>` from the **production tag**, never from `{{DEFAULT_BRANCH}}`
(it may hold unreleased work). Minimal fix, PR to `{{DEFAULT_BRANCH}}`, then a PATCH tag once
staging is green. The merge to `{{DEFAULT_BRANCH}}` is the back-merge.

**Rollback:** redeploy the previous good release. **Never roll back past a migration** — old code
meets a new schema. Check first: `git diff --name-only <last-good>..<bad> -- <migrations dir>`;
non-empty means forward-fix with a corrective migration instead.

**What not to do (release):**

- ❌ Tag without a GO from `/pre-release-audit`, or on a red/untriaged CI run of the release head.
- ❌ Tag from a feature branch or `{{DEFAULT_BRANCH}}` — tags come from `release/vX.Y.Z` only.
- ❌ Lightweight tags — always `git tag -a` (annotated tags carry author, date and message).
- ❌ Tag with mismatched manifest versions, or forget to merge the release branch back.
- ❌ Publish the GitHub Release before the production health check is green.
- ❌ Delete a release branch a deploy target still pins; recreate it from the tag if it happened.
- ❌ Merge a PR that needs an operator step without its Release Ops Ledger row.
- ❌ Cut a hotfix from `{{DEFAULT_BRANCH}}` when it holds unreleased work.
- ❌ Roll back by redeploying an older build when the bad release included a migration.
- ❌ Push tags or release branches on the user's behalf — agents print the command; a human runs it.
