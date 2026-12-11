# {{PROJECT_NAME}} — Release Runbook

> Managed by dev-kit (`release` pack). Execute top to bottom; tick each box in the release
> tracking issue. Rules and rationale: [`RELEASE_STRATEGY.md`](RELEASE_STRATEGY.md).
> An agent can drive this with `/release vX.Y.Z`; it stops at every **[human]** step.

Replace `X.Y.Z` with the target version throughout.

## Phase A — Prepare

- [ ] Open a release tracking issue `Release vX.Y.Z` and attach the milestone.
- [ ] Confirm the latest `{{DEFAULT_BRANCH}}` commit has green CI:
      `gh run list --repo {{GITHUB_REPO}} --branch {{DEFAULT_BRANCH}} --limit 5`
- [ ] Cut the branch (creates it locally, does not push):
      ```bash
      make release-branch version=X.Y.Z
      git push -u origin release/vX.Y.Z        # [human]
      ```
- [ ] Bump every manifest and commit:
      ```bash
      make release-bump version=X.Y.Z          # shows each manifest it changed
      git add -A && git commit -m "chore(release): bump version to X.Y.Z"
      ```
- [ ] Draft the notes: `make release-changelog` lists the commits since the last tag grouped by
      type; move them into `CHANGELOG.md` under `## [X.Y.Z] - <date>` and into a **draft**
      GitHub Release (external + internal sections — see the strategy §4).
- [ ] Copy every Pending row of `docs/release/RELEASE_OPS_LEDGER.md` (`make release-pending`)
      into the internal notes' **Operator steps** table.
- [ ] List every new migration in the internal notes with its rollback path.

## Phase B — Audit

- [ ] CI is green on the release-branch head SHA (`gh pr checks` on the back-merge PR, or
      `gh run list --repo {{GITHUB_REPO}} --branch release/vX.Y.Z`).
- [ ] Run `/pre-release-audit vX.Y.Z`. Post the report on the tracking issue.
- [ ] Every ❌ FAIL fixed on the release branch (and re-audited). Every ⚠️ WARN explicitly
      accepted by the release owner in the tracking issue. **[human]**

## Phase C — Staging

- [ ] Deploy the release branch to staging (per the Environments table in the strategy).
- [ ] Run each operator step from the internal notes on staging; fill the ledger's staging status.
- [ ] Health check green; human smoke test of the critical path and of every new feature. **[human]**

## Phase D — Tag and publish

- [ ] Tag the release branch head (annotated, refuses a dirty tree or mismatched versions):
      ```bash
      make release-tag version=X.Y.Z
      git push origin vX.Y.Z                    # [human]
      ```
- [ ] Deploy production from the tag; run the operator steps; health check green. **[human]**
      With the deploy workflow (cicd-actions pack, `DEPLOY_ENABLED=true`), pushing the tag starts
      it and it waits for approval on the `production` environment; otherwise `make deploy
      env=production version=vX.Y.Z`.
- [ ] Publish the GitHub Release (it was a draft until now):
      `gh release edit vX.Y.Z --repo {{GITHUB_REPO}} --draft=false` **[human]**
- [ ] Ledger: move this release's Pending rows under `## Archive — vX.Y.Z` with their dates.

## Phase E — Close out

- [ ] Open the back-merge PR `release/vX.Y.Z → {{DEFAULT_BRANCH}}` and merge it once green.
- [ ] **Keep** the release branch (a deploy target may pin it).
- [ ] Close the milestone; close the tracking issue with links to the tag and Release.

## If something goes wrong

| Situation | Do |
|---|---|
| Audit is NO-GO | Fix on the release branch, re-run the audit. Never tag around it. |
| Staging health check fails | Read the deploy logs first (a failing migration often looks like a failed health check). Fix forward on the release branch. |
| Production is broken after deploy | Open an issue with the **Incident** template first, then Strategy §8 — check for migrations before any rollback. Afterwards, write the review from [INCIDENT_REVIEW_TEMPLATE.md](INCIDENT_REVIEW_TEMPLATE.md) and update [OBSERVABILITY_CHECKLIST.md](OBSERVABILITY_CHECKLIST.md) if it was not caught there. |
| Urgent fix needed in production | Strategy §7 — hotfix from the production tag. |
| A tag was pushed by mistake | Do not move it. Supersede it with the next PATCH and note why. |
