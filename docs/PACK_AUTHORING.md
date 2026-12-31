# Writing a pack

A pack is one folder under `packs/`. `kit init` / `kit add` copy it into a project; `kit update`
refreshes it later without losing the project's own edits.

```
packs/<name>/
  pack.json          required — name, description, requires, seedOnly
  instructions.md    optional — the pack's section of CLAUDE.md / copilot-instructions.md / AGENTS.md
  first-steps.json   optional — the pack's day-one steps (below)
  settings.json      optional — fragment merged into the project's .claude/settings.json (placeholders rendered)
  files/             optional — copied to the project root, path for path
```

## pack.json

```json
{
  "name": "testing",
  "description": "One line shown by `kit list`",
  "requires": ["workflow"],
  "seedOnly": ["docs/testing/qa-module-registry.json"]
}
```

- `requires` — packs installed first. `core` is always installed.
- `seedOnly` — files the **project owns** after the first install (a roadmap, a registry, the
  Makefile). `kit update` never touches them. Every other file is kit-owned: `kit update`
  replaces it if the project has not changed it, and writes `<file>.kit-new` if it has.

## instructions.md

Every line is read by an AI agent at the start of every session of every project, whatever the task,
and a long file makes each rule less likely to be followed. So it holds only what applies all the time.

| Text | Goes in |
|---|---|
| A rule that applies whatever the task, or whose breach cannot be undone (data loss, a pushed secret, a human-only step) | `instructions.md`, in one or two lines |
| Rules for one kind of file | `.claude/rules/<name>.md`, loaded when a matching file is opened |
| The steps of one procedure | its command file, or a skill |
| Explanation, tables, options, what a check enforces | a doc under `docs/`, a rule or a command file |

- **Say where the rest is.** One line names the file and when to read it ("Before any schema change,
  read `docs/development/MIGRATION_SAFETY.md`"). A tool that does not load rules or skills finds them
  only this way. The tests fail when a named file is not installed with the pack.
- **Move, never drop.** Text taken out of `instructions.md` is stated in full in the file it moves to.
  Move it to a kit-owned file: a `seedOnly` file never reaches a project that already has it.
- **The budget is 260 lines** for `CLAUDE.md` with every pack installed (`INSTRUCTIONS_BUDGET` in
  `tests/run.sh`). Aim for 15 lines or fewer per pack, and 10 for a stack pack. Raising the budget is
  a decision: do it in the pull request that needs it, and say why.

## first-steps.json

An ordered list of the steps a new project does once this pack is installed. `kit init` prints
the steps of every installed pack (core first) and writes them to `docs/FIRST_STEPS.md`; `kit
doctor` shows each as done (✅), open (☐) or not tracked (·).

```json
[{ "id": "board", "check": "board", "text": "Create the board: `make board-setup`." }]
```

`text` takes the placeholders below. `check` says how `kit doctor` tells the step is done:
`make-vars` (`CHECK_CMD` and `TEST_CMD` are set), `commit` (the repository has a commit), `remote`
(an `origin` remote exists), `board` (`BOARD_NUMBER` is set), or `none` for a step only a person
can confirm. A new check is a case in `step_done` in `bin/kit`, with a test.

A step whose `id` an earlier pack already used **replaces** that step, in its place in the list.
Use it when your pack automates what the earlier step did by hand (workflow replaces core's
`repository` step with `make repo-setup`); otherwise give the step an id of its own.

## Placeholders

Text files are rendered on copy. Use only these variables (from the project's `.kit/kit.json`):

| Placeholder | Example |
|---|---|
| `{{PROJECT_NAME}}` | `Acme Budget` |
| `{{PROJECT_SLUG}}` | `acme-budget` (worktree dirs: `../{{PROJECT_SLUG}}-<issue>-<slug>`) |
| `{{GITHUB_REPO}}` | `acme/budget` — use in every `gh … --repo` and `gh api repos/…` |
| `{{GITHUB_OWNER}}` / `{{GITHUB_REPO_NAME}}` | `acme` / `budget` |
| `{{DEFAULT_BRANCH}}` | `main` |
| `{{BOARD_NUMBER}}` | GitHub Project number; may be empty — scripts read `.kit/kit.json` at run time instead |
| `{{KIT_VERSION}}` | `0.3.0` |
| `{{CODE_OWNER}}` | `@acme/maintainers`, from `kit init --owner`; empty when not given — core's `CODEOWNERS` only |
| `{{HUB_TARGET}}` / `{{HUB_ARTIFACT_SLUG}}` | `pages` (`pages`·`artifact`·`both`·`none`, set by `kit init --hub`) / `""` until the hub pack's first artifact publish — hub pack only |

A file that must contain a literal `{{X}}` for some other templating system cannot be
shipped — `kit doctor` and the kit's tests flag unrendered placeholders.

## The contract between packs

Packs never call stack-specific commands. They rely on:

- **`make check` / `make test` / `make e2e`** — set per project via `CHECK_CMD`, `TEST_CMD`,
  `E2E_CMD` (core `Makefile`, or a stack pack's `make/stack.mk`).
- **`make dev` / `make services-up` / `make services-down`** — running the project locally, set
  via `DEV_CMD`, `SERVICES_UP_CMD`, `SERVICES_DOWN_CMD`. Optional: the services targets do nothing
  when unset, so a pack or workflow may call them in any project. A stack pack sets all six.
- **`make deploy env=<environment> [version=<tag>]`** — runs `DEPLOY_CMD` with `DEPLOY_ENV` and
  `DEPLOY_VERSION`. Optional; no provider is named outside a stack or provider pack.
- **`make/<pack>.mk`** — a pack's own make targets. The core `Makefile` includes `make/*.mk`.
  Every target has a `## description` so `make help` lists it. Name targets so they cannot
  collide with another pack's.
- **`.kit/kit.json`** — run-time config (`.vars.GITHUB_REPO`, `.vars.BOARD_NUMBER`, …). Read it
  with `jq`; never hardcode a project ID.
- **Board statuses are resolved by name at run time** (`scripts/kit/workflow-board.sh`, workflow pack).
  No project node IDs, field IDs or option IDs are ever written into a file.
- **Git hooks** — add executable scripts to `.githooks/pre-commit.d/`, `.githooks/commit-msg.d/`
  (given the message file as `$1`) or `.githooks/pre-push.d/`;
  never replace the core hooks.
- **Scripts** go in `scripts/kit/<pack>-*.sh` (bash, `set -euo pipefail`, shellcheck-clean, and
  the bash 4 guard from an existing script right after it: a stock Mac runs them with bash 3.2,
  and the guard turns a syntax error into a message that says what to install) or
  `scripts/kit/<pack>-*.mjs` (Node ≥ 18, standard library only — Node is always present because
  Claude Code needs it). No npm dependencies in kit tooling.
- **AI surfaces are authored once, in Claude Code's format** — commands in `.claude/commands/`,
  agents in `.claude/agents/`, skills in `.claude/skills/<name>/SKILL.md`, path-scoped rules in
  `.claude/rules/<name>.md`, hooks in `.claude/hooks/`. Never ship `.github/agents`,
  `.github/skills` or `.github/instructions` files: `make ai-sync` generates them in the project.
  Not every tool loads a skill, a rule or a hook by itself, so `instructions.md` names the file to
  read and when (below).

## Agents, skills and rules

| Surface | Frontmatter | Notes |
|---|---|---|
| `.claude/agents/<name>.md` | `name` (= file name), `description` (when to use it), optional `tools`, `model`, `color` | Copilot gets `name` + `description` + body |
| `.claude/skills/<name>/SKILL.md` | `name` (= folder; lowercase, digits, hyphens; ≤ 64), `description` (what + when; ≤ 1024), optional `license` | Under 500 lines; detail in `references/*.md` beside it |
| `.claude/rules/<name>.md` | `description`, `paths:` (YAML list of quoted globs) | Becomes a Copilot `.instructions.md` with `applyTo` |

Keep frontmatter values on one line. A rule belongs to the pack whose files it governs (the
Makefile rule is in `core`, the workflow-file rule in `cicd-actions`).

## Hooks

A pack that ships a hook ships **one Node script** that accepts both payloads — Claude Code
(`tool_name`, `tool_input`; deny with `hookSpecificOutput.permissionDecision`) and Copilot
(`toolName`, `toolArgs`; deny with a top-level `permissionDecision`) — registered in the pack's
`settings.json` and in `files/.github/hooks/<pack>.json` (`version: 1`, `preToolUse`). Copilot
denies the tool call when a hook exits non-zero, so a hook exits 0 and decides through its JSON;
a crash must allow, not brick the agent. Every hook has a `node:test` suite. The `guards` and
`db-safety` packs are the reference.

## Stack packs

A `stack-*` pack is the only place a toolchain may be named. It ships `make/stack.mk`, which sets
the six commands only when the project has not (`ifeq ($(strip $(CHECK_CMD)),)`), the toolchain
pin the CI setup action reads, a lockfile, a path-scoped rule `.claude/rules/stack-<name>.md` with the
details `instructions.md` points to, and starter code whose check, test and e2e pass on a
fresh clone: the kit's tests run them. Starter files are `seedOnly`; `make/stack.mk` is kit-owned.
`stack-node` and `stack-python` are the models. A project installs one stack pack: they all ship
`make/stack.mk`, so `kit` warns when a second one is added.

## Catalogs and plugins

- `catalog/skills.json` — third-party skills: `repo`, `path`, `ref` (full 40-character commit
  SHA), `license`, `description`. Add only skills under an open licence, and bump `ref`
  deliberately after reading the diff.
- `catalog/mcp.json` — MCP servers: `description`, `env` (variables the user must set) and the
  `server` entry for `.mcp.json`. Header and env values are `${VAR}` references, never secrets.
- After changing an agent, skill or guard hook, run `bash tools/build-plugins.sh` and commit
  `plugins/`; the tests fail when it is out of date.

## Content rules (this repository is public)

- **Generic.** No product names, domains, people, emails, hostnames, IDs or incident numbers
  from any project. Explain a rule with one line of *why* instead of an incident story.
- **Stack-neutral** outside `stack-*` packs: say "the backend developer agent", "`make test`",
  "the migration tool" — not Jest, Prisma or Express.
- **Tool-neutral where it costs nothing:** a command file is a procedure any agent can follow.
- Keep `instructions.md` short, within the budget [above](#instructionsmd).
