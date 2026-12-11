# {{PROJECT_NAME}} — AI Instructions

> Read by Claude Code (`CLAUDE.md`), GitHub Copilot (`.github/copilot-instructions.md`) and other
> agents (`AGENTS.md`). The three files are identical: **edit `CLAUDE.md`, then run
> `make instructions-sync`** — the pre-commit hook refuses a commit where they differ.
> Sections between `<!-- kit:… -->` markers are managed by [dev-kit](https://github.com/joresa/dev-kit)
> and replaced by `kit update`; write project rules in the section at the bottom.

**Tools that cannot run slash commands:** every `/command` named here is a plain procedure in
`.claude/commands/<command>.md`, and every agent role is described in `.claude/agents/<role>.md`.
Open the file and follow it step by step — the rules are the same whichever tool runs them.

**AI setup is authored once, under `.claude/`.** Agents (`.claude/agents/`), skills
(`.claude/skills/<name>/SKILL.md`) and path-scoped rules (`.claude/rules/*.md`, `paths:`) are the
sources; `make ai-sync` writes the Copilot copies (`.github/agents/*.agent.md`, `.github/skills/`,
`.github/instructions/*.instructions.md`) and the pre-commit hook refuses a commit where they are
stale. Never edit a generated copy. Third-party skills are installed from their source at a pinned
commit with `kit skills add <name>`, never pasted in. MCP servers live in `.mcp.json` (read by
Claude Code, Copilot CLI and VS Code); secrets in it are `${VAR}` references, never values.

## Ground rules

- **Issue first.** No work without a GitHub issue. Branches are `<type>/<issue>-<slug>`
  (`feature`, `fix`, `docs`, `refactor`, `chore`, `enhancement`, `test`); `release/v*` and
  `hotfix/*` are exempt. The pre-push hook enforces this.
- **Never commit to or push `{{DEFAULT_BRANCH}}`.** Everything lands through a pull request. The one
  exception is the bootstrap: the first commit of a new repository and its first push to a remote
  that has no `{{DEFAULT_BRANCH}}` yet, which the hooks allow once.
- **One issue, one branch, one PR.** Never mix two issues in one branch.
- **The three commands.** `make check` (lint + typecheck) before every commit, `make test`
  before every PR, `make e2e` for end-to-end. Each project sets `CHECK_CMD`, `TEST_CMD` and
  `E2E_CMD` once (in `Makefile` or a stack pack); every procedure in this file calls the `make`
  target, never a stack-specific command, so the workflow is the same in every stack.
- **Running it locally.** `make services-up` starts what the project depends on (database, queue,
  …), `make dev` runs the app, `make services-down` stops the services. They run `SERVICES_UP_CMD`,
  `DEV_CMD` and `SERVICES_DOWN_CMD`, set the same way as the three commands. Agents use these
  targets too, never a hand-typed start command, so a local run and CI start the same things.
- **Seed data is invented, never production data.** Seed and fixture data lives in the repository,
  beside the code that loads it (the project section below names the folder). It never contains
  a copy, export or sample of production data, or a real person's details: a development
  database is shared, backed up and pasted into chats far more freely than production.
- **A refusal is the gate working.** When a hook, guard test or tool refuses, fix the cause.
  Never `--no-verify`, never override a data-loss prompt, never skip or disable a test to get green.
- **Report faithfully.** Say what was run, what passed, what was skipped and why.
- **Secrets never enter the repo or a chat.** `.env` is ignored; `.env.example` lists every
  variable with a safe placeholder and is updated in the same PR that adds a variable.
- **Conventional commits:** `<type>[(scope)][!]: <what changed>`, with a type from `feat`, `fix`,
  `perf`, `refactor`, `docs`, `test`, `chore`, `ci`, `build`. The `commit-msg` hook refuses anything
  else (merges, reverts and `fixup!` commits pass), because the release changelog groups commits
  by this prefix and a commit without it is lost there.

## Hard rules for agents

- Read the issue **and every comment on it** before writing code: `gh issue view <N> --comments`.
- Prefer `git` and the `gh` CLI (REST: `gh api`) over GitHub MCP tools; they are cheaper and
  do not share a GraphQL budget with other agents.
- At most 4 agents in parallel when any of them touch GitHub; lifecycle stages of one issue
  run one at a time.
- Temporary files (review JSON, PR bodies, summaries) go in a scratch directory outside the
  working tree, so the worktree stays clean.
