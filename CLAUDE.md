# dev-kit — instructions for working on the kit itself

This repository **is** the kit. Projects get their CLAUDE.md from `packs/*/instructions.md`;
this file only covers changing dev-kit.

- Read [docs/PACK_AUTHORING.md](docs/PACK_AUTHORING.md) before adding or changing a pack, and
  [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) before changing `bin/kit`.
- **Issue first.** Branches are `<type>/<issue>-<slug>`; one issue, one branch, one PR, `Closes #N`.
- **Review before the PR.** Review the branch diff (`git diff main...HEAD`, `/code-review` when
  available) before opening a pull request, fix what it finds, and post the result on the PR: a
  recorded review is the gate this kit gives every project. People: see [CONTRIBUTING.md](CONTRIBUTING.md).
- **Public repository.** Nothing from any private project: no product names, people, emails,
  hostnames, domains, GitHub Project/field/option IDs, issue or ADR numbers, incident stories.
  Explain a rule with one line of *why*. `tests/run.sh` scans for emails and Project IDs; put any
  extra private terms in a git-ignored `.privacy-terms` file (one per line) so the scan covers them.
- **Stack-neutral** outside `stack-*` packs: packs call `make check|test|e2e`, never a framework.
- **Tooling has no dependencies:** bash 4 + git + jq for `bin/kit`; bash or Node ≥ 18 standard
  library for pack scripts.
- `bash tests/run.sh` must pass before every PR (CI runs it on Linux and macOS). Add a test for
  every `bin/kit` behaviour you change and a `node:test` suite for every pack script.
- Bump `VERSION` and add a `CHANGELOG.md` entry in any PR that changes what a project receives.
