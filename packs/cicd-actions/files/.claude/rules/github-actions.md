---
description: Rules for GitHub Actions workflow and composite action files
paths:
  - ".github/workflows/**"
  - ".github/actions/**"
---

# GitHub Actions rules

- **Least-privilege `permissions:`** — set `permissions: contents: read` (or tighter) at the top of
  every workflow and widen per job only where needed. The default token is broader than any job needs.
- **Pin third-party actions to a full commit SHA**, with the version in a comment
  (`uses: owner/action@<40-char sha> # v4.1.0`). A tag can be moved to malicious code; a SHA cannot.
  GitHub's own actions (`actions/*`, `github/*`) are pinned to a major version. Dependabot keeps
  both current.
- **Never `pull_request_target` with a checkout of the PR's code** — it runs untrusted code with
  write tokens and secrets. Use `pull_request`, or keep `pull_request_target` to metadata-only jobs.
- **Workflow changes are code:** they go through a PR and review like any other change.
- **Secrets** live only in GitHub Actions secrets / environment secrets, read via `secrets.*`. Never
  pass them to PR-triggered jobs from forks.
- **Never echo secrets** or pass them on a command line; pass via `env:`, and never interpolate
  untrusted input (`github.event.*` expressions: titles, bodies, branch names) directly into a
  `run:` script — assign it to an env var first. Script injection runs with the job's token.
- **`concurrency`** group per workflow and ref, with `cancel-in-progress: true` for PR runs, so a new
  push cancels its superseded run.
- **`timeout-minutes` on every job** — a hung job otherwise burns minutes for hours.
- **Cache dependencies** (the setup action's built-in cache or `actions/cache` keyed on the lockfile).
- **Call `make` targets** (`make check`, `make test`, `make e2e`) instead of duplicating commands —
  CI and local runs must not drift. Shared setup goes in `.github/actions/setup-project`.
- Required checks have stable job names; renaming a job silently drops it from branch protection.

## What is installed

| File | Does |
|---|---|
| `ci.yml` | `make check`, `make test`, `make e2e` when the repo variable `RUN_E2E=true`, and a `CI result` job to mark as the required check |
| `security.yml` | gitleaks secret scan, Semgrep OSS, dependency audit — on PRs and weekly |
| `pr-hygiene.yml` | branch `<type>/<issue>-<slug>` naming an existing issue, PR body has `Closes #N`; `release/*`, `hotfix/*`, `dependabot/*` exempt |
| `deploy.yml` | runs `make deploy` (below) |
| `.github/actions/setup-project/action.yml` | toolchain setup; project-owned — edit it for the stack |

## Deploys

`deploy.yml` starts on a release tag (`vX.Y.Z`) or by hand, only when the repo variable
`DEPLOY_ENABLED=true`, and waits for approval on the GitHub Environment it names (`production` for a
tag). It runs `make deploy env=<environment> version=<tag>`; what that does is `DEPLOY_CMD` in the
`Makefile`. Deploy credentials are that environment's secrets.

## Reading a run

- `gh run list --repo {{GITHUB_REPO}} --branch <branch>`, `gh run view <id>`, `gh pr checks <PR>`.
- **"Checks failed" is not "the run could not start".** Billing, exhausted minutes or a runner outage
  show as jobs that never started, or failed in seconds with an annotation.

## Switching a job off temporarily

For an outage or a broken third-party scanner, set the repo variable
`gh variable set CI_DISABLED_JOBS --body "e2e" --repo {{GITHUB_REPO}}` (comma list of job ids: `check`,
`test`, `e2e`, `secrets`, `sast`, `dependencies`). Record why on an issue. The job shows as `skipped`
— never as a pass. **Switch it back** as soon as the cause is gone:
`gh variable delete CI_DISABLED_JOBS --repo {{GITHUB_REPO}}`. `RUN_E2E` works the same way.
