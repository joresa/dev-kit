# {{PROJECT_NAME}} — AI Instructions

> Read by Claude Code (`CLAUDE.md`), GitHub Copilot (`.github/copilot-instructions.md`) and other
> agents (`AGENTS.md`). The three files are identical: **edit `CLAUDE.md`, then run
> `make instructions-sync`** — the pre-commit hook refuses a commit where they differ.
> Sections between `<!-- kit:… -->` markers are managed by [dev-kit](https://github.com/joresa/dev-kit)
> and replaced by `kit update`; write project rules in the section at the bottom.

**This file holds the rules that apply all the time. The rules for one kind of work are in the file
a section names: open it before you start that work.** They are as binding as this file, whether or
not your tool loads them by itself. A `/command` is a plain procedure in
`.claude/commands/<command>.md` and an agent role is `.claude/agents/<role>.md`: a tool that cannot
run them follows the file step by step. Changing any of these files, or `.mcp.json`:
`.claude/rules/ai-setup.md`.

## Ground rules

- **Issue first.** No work without a GitHub issue. Branches are `<type>/<issue>-<slug>`
  (`feature`, `fix`, `docs`, `refactor`, `chore`, `enhancement`, `test`); `release/v*` and
  `hotfix/*` are exempt. The pre-push hook enforces this.
- **Never commit to or push `{{DEFAULT_BRANCH}}`.** Everything lands through a pull request. The one
  exception, which the hooks allow once, is the first commit of a new repository and its first push
  to a remote that has no `{{DEFAULT_BRANCH}}` yet.
- **One issue, one branch, one PR.** Never mix two issues in one branch.
- **Use the `make` targets, never a stack command:** `make check` (lint + typecheck) before every
  commit, `make test` before every PR, `make e2e` for end-to-end. To run it locally:
  `make services-up`, `make dev`, `make services-down`. What they run: `.claude/rules/makefile.md`.
- **Seed data is invented, never production data:** no copy, export or sample of it, and no real
  person's details, because a development database is shared far more freely than production. It
  lives beside the code that loads it (the project section names the folder).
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
- Use `git` and the `gh` CLI (REST: `gh api`), not GitHub MCP tools; they are cheaper and do not
  share a GraphQL budget with other agents.
- At most 4 agents in parallel when any of them touch GitHub; lifecycle stages of one issue
  run one at a time.
- Temporary files (review JSON, PR bodies, summaries) go in a scratch directory outside the
  working tree, so the worktree stays clean.
