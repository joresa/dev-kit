## CI/CD — GitHub Actions

Workflows in `.github/workflows/`: `ci.yml` (`make check`, `make test`, `make e2e` when the repo
variable `RUN_E2E=true`, and a `CI result` job to mark as the required check), `security.yml`
(gitleaks secret scan, Semgrep OSS, dependency audit — on PRs and weekly), `pr-hygiene.yml`
(branch `<type>/<issue>-<slug>` naming an existing issue, PR body has `Closes #N`; `release/*`,
`hotfix/*`, `dependabot/*` exempt). Toolchain setup: `.github/actions/setup-project/action.yml`
(project-owned — edit it for the stack). CI calls the same `make` targets as a laptop, so a
local `make check && make test` predicts CI.

- **Deploys run `make deploy`.** `deploy.yml` starts on a release tag (`vX.Y.Z`) or by hand, only
  when the repo variable `DEPLOY_ENABLED=true`, and waits for approval on the GitHub Environment it
  names (`production` for a tag). It runs `make deploy env=<environment> version=<tag>`; what that
  does is `DEPLOY_CMD` in the `Makefile`. Deploy credentials are that environment's secrets.
- **A red check is a real signal.** Open the log (`gh run view <id> --log-failed`) before
  concluding anything; never call a failure "flaky" or "infra" without evidence.
- **Distinguish "checks failed" from "the run could not start".** Billing, exhausted minutes or a
  runner outage show as jobs that never started or failed in seconds with an annotation. That is
  an account problem, not a code result — and it is not a pass either. Say which it was.
- **Merge-ready = every check green on the PR head SHA** (`gh pr checks <PR>`). A green run on an
  older commit, a `skipped` job, or a local run is not evidence. Quote the run and SHA.
- **Never skip, disable, `.only` or weaken a test or check to get green.** Fix the cause; a
  genuine false positive is suppressed narrowly (one rule, one line, with a reason), in review.
- **Workflow changes are code.** They go through a PR and review like any other change; pin
  actions to a major version (Dependabot keeps them current); keep `permissions:` minimal per job.
- **Secrets** live only in GitHub Actions secrets / environment secrets, read via `secrets.*`.
  Never echo them, never pass them to PR-triggered jobs from forks, never put one in a
  public-prefixed client variable (`VITE_*`, `NEXT_PUBLIC_*`, …) — those ship to the browser.
- **Untrusted input** (PR title/body, branch names) reaches a `run:` script only through `env:`,
  never via direct expression interpolation.
- **Switching a job off temporarily** (an outage, a broken third-party scanner): set the repo
  variable `gh variable set CI_DISABLED_JOBS --body "e2e" --repo {{GITHUB_REPO}}` (comma list of
  job ids: `check`, `test`, `e2e`, `secrets`, `sast`, `dependencies`). Record why on an issue.
  The job shows as `skipped` — never as a pass. **Switch it back** as soon as the cause is gone:
  `gh variable delete CI_DISABLED_JOBS --repo {{GITHUB_REPO}}`. `RUN_E2E` works the same way.
- Read runs with `gh run list --repo {{GITHUB_REPO}} --branch <branch>`, `gh run view <id>`,
  `gh pr checks <PR>`.
