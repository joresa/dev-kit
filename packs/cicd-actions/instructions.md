## CI/CD — GitHub Actions

- CI (`.github/workflows/`) calls the same `make` targets as a laptop, so a local
  `make check && make test` predicts it. Read a run with `gh pr checks <PR>` and
  `gh run view <id> --log-failed`.
- **A red check is a real signal.** Open the log before concluding anything; never call a failure
  "flaky" or "infra" without evidence. A run that could not *start* (billing, minutes, a runner
  outage) is an account problem: not a code result, and not a pass either. Say which it was.
- **Merge-ready = every check green on the PR head SHA.** A green run on an older commit, a `skipped`
  job, or a local run is not evidence. Quote the run and SHA.
- **Never skip, disable, `.only` or weaken a test or check to get green.** Fix the cause; a genuine
  false positive is suppressed narrowly (one rule, one line, with a reason), in review.
- **Never put a secret in a public-prefixed client variable** (`VITE_*`, `NEXT_PUBLIC_*`, …): those
  ship to the browser. CI secrets live only in GitHub Actions or environment secrets.
- Before editing a workflow, setting up a deploy, or switching a CI job off for an outage, read
  `.claude/rules/github-actions.md`.
