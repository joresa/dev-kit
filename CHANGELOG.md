# Changelog

All notable changes to dev-kit. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
versioning: [SemVer](https://semver.org/). 0.12.0 is the first tagged release; for the versions before
it, the date is the day the change was made.

## [0.14.0] — unreleased

### Added
- **`stack-python`, a Python stack pack.** A starter with no dependencies: `make check`,
  `make test`, `make e2e` and `make dev` work right after `kit init --packs …,stack-python`, with a
  small HTTP app, `unittest` unit and end-to-end tests, `.python-version` and lockfiles.
  `make stack-install` creates `.venv`, which the targets then use, and `make stack-lock` refreshes
  the lockfiles from `pyproject.toml`.

### Changed
- **A new project's `.gitignore` covers Python** (`.venv/`, `.venv-lock/`, `__pycache__/`,
  `*.egg-info/`). A project installed earlier keeps its own file: add those lines when adding
  `stack-python` (`make stack-install` says so when they are missing).
- **`kit init` and `kit add` warn about a second stack pack**, because only the last one's commands
  run.

### Fixed
- The project slug no longer starts or ends with a dash, and is never empty, when the project name
  has characters outside `a-z` and `0-9`. Package managers refuse such a name.

## [0.13.0] — unreleased

### Changed
- **The AI instruction file is less than half as long:** 239 lines with every pack installed, down from 528.
  It keeps the rules that apply all the time. The rules for one kind of work moved to a file it names
  and tells the agent to read first: `docs/workflow/LIFECYCLE.md`, `docs/release/RELEASE_STRATEGY.md`,
  `docs/development/MIGRATION_SAFETY.md`, `/hub` and the rules in `.claude/rules/`.
  **When you update:** if you edited one of those files, `kit update` keeps yours and writes the new
  one as `<file>.kit-new`. Merge it, because the moved rules are in it.

### Added
- Files the moved text lives in: `.claude/rules/ai-setup.md` (core), `.claude/rules/qa-docs.md`
  (testing), `.claude/rules/stack-node.md` (stack-node) and `docs/development/AGENT_GUARDS.md` (guards).
- For pack authors: a budget of 260 lines for the composed file, enforced by the tests, and a section
  in `docs/PACK_AUTHORING.md` on what belongs in `instructions.md`.

### Fixed
- cicd-actions: the instructions and the workflow-file rule disagreed on pinning actions. Third-party
  actions are pinned to a commit SHA; GitHub's own to a major version, as the shipped workflows do.

## [0.12.0] — 2026-12-29

The first tagged release.

### Changed
- **`make kit-update` takes the latest release**, not the newest commit on `main`, when the kit
  comes from the cache. A project installed from something newer than the latest release gets the
  newest commit, so an update never goes back to an older kit. A project installed before this
  version still runs its old wrapper once, so its next update takes the newest commit.

### Fixed
- The changelog has a heading for every version again (0.4.2 and 0.5.0 to 0.8.0 had lost theirs).

## [0.11.0] — 2026-12-10

### Added
- **core: a `commit-msg` hook checks the conventional-commit rule.** A subject must be
  `<type>[(scope)][!]: <what changed>` with a type from `feat`, `fix`, `perf`, `refactor`, `docs`,
  `test`, `chore`, `ci`, `build`: the types the release changelog groups by. Merges, reverts and
  `fixup!` / `squash!` / `amend!` commits pass. Packs add their own checks in
  `.githooks/commit-msg.d/`.

### Changed
- The instructions list the full set of commit types (they named six before). A project that
  updates gets the hook: from then on a commit with any other subject is refused.

## [0.10.0] — 2026-12-10

### Added
- **Day-one checklist.** `kit init` ends by printing an ordered list of first steps (set the make
  commands, commit, create and protect the repository, `make board-setup`, `/new-issue`,
  `/ship-issue`) and installs it as `docs/FIRST_STEPS.md`. Packs ship their steps in
  `first-steps.json`, so a step appears only when its pack is installed, a later pack can replace
  a step by its id (workflow turns the manual repository step into `make repo-setup`), and
  `kit doctor` marks each step done or open.

### Changed
- **`make help` groups targets by pack** instead of one alphabetical list.

## [0.9.0] — 2026-12-10

### Added
- **`make deploy env=<environment> [version=<tag>]`** (core): runs the project's `DEPLOY_CMD` with
  `DEPLOY_ENV` and `DEPLOY_VERSION`, and refuses to run without an environment.
- **cicd-actions: a deploy workflow skeleton.** `deploy.yml` starts on a release tag or by hand,
  waits for approval on the GitHub Environment it names, and runs `make deploy`. It names no
  provider, and is off until the repository variable `DEPLOY_ENABLED=true` is set.
- **release: an observability checklist** (structured logs, error tracking, health endpoint, alert
  owner) that the project fills in, and `/pre-release-audit` checks as dimension 11.
- **release: an Incident issue template and a blameless review template**, linked from the
  runbook and the rollback section of the strategy.

## [0.8.0] — 2026-12-10

### Added
- **`stack-node`, the first stack pack.** A Node starter with no dependencies: `make/stack.mk` sets
  `make check`, `make test`, `make e2e` and `make dev`, and the project gets a small HTTP app, a
  unit test, an end-to-end test that starts the real server, `.nvmrc` and a lockfile. All three
  commands pass right after `kit init --packs …,stack-node`, locally and in the cicd-actions CI.
- **Without a stack pack, `make check`, `make test` and `make e2e` show an example** of setting
  the commands by hand next to the "not set" message.

## [0.7.0] — 2026-12-10

### Added
- **A contract for running the project locally.** core adds `make dev` (`DEV_CMD`),
  `make services-up` (`SERVICES_UP_CMD`) and `make services-down` (`SERVICES_DOWN_CMD`), set the
  same way as the three commands. `make dev` says when it is not set; the services targets do
  nothing when the project has no services.
- **The e2e CI job starts and stops services** with those targets, and `/write-e2e` uses them.
- **The instructions say where seed data lives and that it is never production data**, and the
  project section has a "Local environment" entry to fill in.

### Changed
- A project installed earlier keeps its own `Makefile`: add `DEV_CMD ?=`, `SERVICES_UP_CMD ?=`
  and `SERVICES_DOWN_CMD ?=` there to set them. The targets work without those lines.

## [0.6.0] — 2026-12-10

### Added
- **The kit is reachable from an installed project.** core installs `scripts/kit/kit`, a wrapper
  that finds the kit by itself: `KIT=<dir>`, then `../dev-kit`, then a clone it keeps in
  `~/.cache/dev-kit`. From the cache, `update` runs the newest kit and every other command runs
  the commit the project was installed from. It warns when a checkout is older than the project.
- **`make kit-update` and `make kit-add pack=…`**, and `make kit-doctor` no longer needs `KIT=`.
- **cicd-actions: optional `kit doctor` step in CI**, switched on with the repository variable
  `RUN_KIT_DOCTOR=true`.

## [0.5.0] — 2026-12-10

### Added
- **The files the instructions refer to now exist after install.** core installs `.env.example`,
  a short `README.md`, `SECURITY.md` (private reporting through GitHub) and `.github/CODEOWNERS`;
  workflow installs `docs/architecture/` with an ADR template and an index, and the Solutions
  Architect agent points at them. Each is installed once and then belongs to the project: a file
  that already exists is never overwritten, at `kit init` or `kit update`.
- **`kit init --owner @user|@org/team`** writes the default owner to `.github/CODEOWNERS`. Without
  it the file has no owner and `kit doctor` says so (advisory).

## [0.4.2] — 2026-12-10

### Fixed
- **db-safety: the Copilot fallback scan cannot lose a match.** Without Node, `guard-tool.sh`
  piped the payload into `grep -q` under `pipefail`, where an early match can be reported as a
  failure and the destructive command is not denied. It now reads the payload without a pipe.
  Found by shellcheck 0.12 (SC2337).

## [0.4.1] — 2026-12-10

### Fixed
- **A stock Mac gets a clear message instead of a syntax error.** The scripts a project receives
  in `scripts/kit/` (`workflow-board.sh`, `workflow-repo.sh`, `workflow-worktree.sh`,
  `release-bump.sh`) now start with the same bash 4 guard as `bin/kit`, so a teammate on macOS's
  bash 3.2 is told to `brew install bash`.
- **`kit doctor` checks the bash on `PATH`** and fails with the fix when it is older than 4.

## [0.4.0] — 2026-12-06

### Added
- **`make repo-setup` (workflow pack): the server-side half of the gates.** It creates the GitHub
  repository if it is missing (private unless `visibility=public`), adds `origin`, pushes the
  first commit, makes squash the only merge method and puts a ruleset on the default branch:
  changes only by pull request, no force-push, no deletion, and the `CI result` check required
  when the project has the cicd-actions workflow. It is a dry run unless `apply=1`, changes only
  what differs, and keeps rules, required checks and approval counts added by hand.
- **`kit doctor` reports whether the default branch is protected on GitHub** (when `gh` is
  authenticated). It is advisory and does not change doctor's exit status.
- `kit init` names `make repo-setup` as the next step when the workflow pack is installed.

## [0.3.1] — 2026-12-05

### Fixed
- **A new project can publish its first commit.** The core pre-push hook refused every push of
  the default branch, including the first one to an empty remote, so the only way to bootstrap a
  repository was `--no-verify`. The first push is now allowed when the remote does not have the
  default branch yet, and refused every time after that.
- **The pre-push rules follow the refs being pushed, not the branch checked out.** Pushing a
  work branch onto the default branch (`git push origin <branch>:main`) is refused, the default
  branch cannot be deleted, and tags and deletions of merged work branches go through from any
  branch. Pack hooks in `.githooks/pre-push.d/` now receive the pushed refs on stdin.

## [0.3.0] — 2026-12-05

### Added
- **One AI setup for Claude Code and Copilot.** Agents, skills and path-scoped rules are written
  once under `.claude/`; `make ai-sync` (core) generates `.github/agents/*.agent.md`,
  `.github/skills/` and `.github/instructions/*.instructions.md`, and the pre-commit hook and
  `kit doctor` refuse stale copies.
- **`agents` pack:** DevOps Engineer and Security Expert agents, a domain-specialist template,
  the `devops` skill, a `domain-content` skill template, `/new-agent` and `/new-skill`.
- **Orchestrator agent** (workflow): batch mode for `/ship-issue`.
- **`guards` pack:** a tool guardian (destructive shell, pipe-to-shell, force pushes, hook
  bypasses) and a secret scanner for file writes, as one script per hook serving both Claude Code
  and Copilot.
- **Path-scoped rules:** Makefile (core), accessibility (workflow), tests (testing) and GitHub
  Actions workflows (cicd-actions).
- **`kit skills list|add|update|remove`:** third-party skills installed from their own repository
  at a pinned commit (`catalog/skills.json`), with their licence and a checksum; nothing vendored.
- **`kit mcp list|add`** and `kit init --mcp a,b`: MCP servers from `catalog/mcp.json` into
  `.mcp.json`, secrets as `${VAR}` references only.
- **Claude Code plugin marketplace:** `/plugin marketplace add joresa/dev-kit`, then
  `devkit-guards` and `devkit-team`, generated from the packs by `tools/build-plugins.sh`.

## [0.2.0] — 2026-12-05

### Added
- **Design stage** in the lifecycle, between Refinement and Arch Review, for issues labelled
  `needs-design`. A new UI Designer agent proposes 2–3 mockup options for full-lifecycle UI
  work, or one mockup for a fast-track layout tweak. The owner's pick is a human gate, and the
  accepted mockup is part of the spec.
- **`hub` pack**, replacing `design`: one static site per project in `docs/hub/`.
  - Tabs: Product, Designs, System design, Workflows, QA, CI/CD, Security, Environment,
    Integrations.
  - A dependency-free diagram kit, four-part design pages, and pages stamped as verified
    against a commit.
  - `/hub` with `propose`, `decide`, `ship`, `diagram`, `page`, `status` and `publish`.
  - `hub-check` guard.
- `kit init --hub pages|artifact|both|none` chooses where the hub is published: GitHub Pages
  (a deploy workflow), a private claude.ai artifact, or both.

### Changed
- The board has 10 statuses. `make board-setup` adds `Design` and the `needs-design` label.

### Removed
- `design` pack; its guide and templates moved into `hub`.

## [0.1.0] — 2026-12-05

### Added
- `bin/kit`: `list`, `init`, `add`, `update`, `doctor`. Resolves pack dependencies, renders
  `{{PLACEHOLDERS}}`, uses checksums so updates never overwrite local edits (`*.kit-new`),
  generates `CLAUDE.md`, `.github/copilot-instructions.md` and `AGENTS.md` from one source, and
  merges `.claude/settings.json`.
- Packs: `core`, `workflow`, `testing`, `db-safety`, `release`, `cicd-actions`, `design`.
- Self-tests (`tests/run.sh`) and CI on Linux and macOS: shellcheck, pack unit tests, the install
  matrix, update behaviour, and a privacy scan.
