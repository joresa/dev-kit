# dev-kit

**An installable engineering workflow for software projects: issues, refinement, architecture,
development, testing, CI/CD, release and design, run by a human together with AI agents.**

Most project templates give you folders and a linter config. dev-kit gives you the *process*:
how an idea becomes an issue, how it is refined and reviewed before code is written, how it is
built, tested, reviewed, merged and released, and the guardrails that keep AI agents (and people)
from cutting corners on the way. It was extracted from a production product built this way and
made generic, so every new project starts with the same discipline on day one.

```bash
git clone https://github.com/joresa/dev-kit ~/dev-kit
~/dev-kit/bin/kit init my-app --name "My App" --repo me/my-app --owner me \
  --packs workflow,agents,testing,db-safety,guards,cicd-actions,release,hub,stack-node \
  --mcp context7,playwright --skills skill-creator
cd my-app && cat docs/FIRST_STEPS.md   # the ordered first steps; `kit doctor` shows which are open
git add -A && git commit -m "chore: initial commit"
make repo-setup            # dry run: what it would create and protect on GitHub
make repo-setup apply=1    # repository, first push, branch protection
```

`stack-node` makes `make check`, `make test` and `make e2e` pass from the first minute;
`stack-python` does the same for Python. On another stack, leave it out and set the three commands
in the `Makefile`; until then they answer "not set". `--owner` is the GitHub user or team written
to `.github/CODEOWNERS`.

`kit init` ends by printing the day-one steps: set the three make commands, commit, create and
protect the repository, run `make board-setup`, open the first issue with `/new-issue` and ship it
with `/ship-issue`. The same list is installed as `docs/FIRST_STEPS.md`, a pack's steps appear only
when that pack is installed, and `kit doctor` marks which are still open. `make help` lists every
target, grouped by pack.

## What you get

```mermaid
flowchart LR
  A[Backlog] --> B[Refinement<br/><sub>Business Analyst + Product Owner</sub>]
  B -- needs-design --> J[Design<br/><sub>UI Designer · owner picks a mockup</sub>]
  B -- no UI surface --> C[Arch Review<br/><sub>Solutions Architect · ADRs</sub>]
  J --> C
  C --> D[QA Scenarios<br/><sub>QA Engineer · Gherkin</sub>]
  J -. fast-track layout tweak .-> D
  D --> E[Ready for Dev]
  E --> F[In Progress<br/><sub>Developer · worktree · tests</sub>]
  F --> G[QA in Progress<br/><sub>review on the PR · CI green on head SHA · E2E</sub>]
  G --> H[Manual QA]
  H --> I[Done<br/><sub>human only</sub>]
```

| Pack | What it adds |
|---|---|
| **core** (always) | One set of AI instructions for Claude Code, GitHub Copilot and other agents (`CLAUDE.md` = `.github/copilot-instructions.md` = `AGENTS.md`, sync enforced); agents, skills and rules authored once and mirrored for Copilot (`make ai-sync`); git hooks (no commits to `main`, issue-numbered branches); the `make check \| test \| e2e` contract |
| **workflow** | The issue lifecycle above with three lanes (full, fast-track, express) and an owner-gated Design stage for UI work; agent roles (Business Analyst, Product Owner, UI Designer, Solutions Architect, Developer); `/new-issue`, `/ship-issue` (issue → merged PR, end to end), `/code-review`, `/security-review`, `/write-pr`, `/dev-summary`, `/sprint-plan`; GitHub Project board setup and sync; `make repo-setup` for the GitHub side (repository, first push, a ruleset that protects the default branch); one-worktree-per-issue tooling |
| **agents** | More of the AI team: DevOps Engineer and Security Expert agents, the `devops` skill (deploys, migrations on deploy, env vars, rollback, new-provider checklist), a domain-specialist agent and content skill for you to fill in, `/new-agent` and `/new-skill` |
| **testing** | QA Engineer agent, `/write-gherkin`, `/write-e2e`; per-module QA docs with append-only scenario IDs; a checker that keeps docs, Gherkin and E2E specs in step; the E2E gate before QA |
| **db-safety** | A Claude Code / Copilot hook that blocks destructive database commands across common stacks; the expand-contract migration protocol and review checklist |
| **guards** | Hooks that stop an AI agent before it runs a destructive shell command (`rm -rf /`, pipe-to-shell, force-push to `main`, `--no-verify`) or writes a secret into a file, the same scripts for Claude Code and Copilot |
| **cicd-actions** | GitHub Actions for check/test/e2e, secret scanning, SAST and dependency audits, PR hygiene, Dependabot; a deploy workflow skeleton that runs `make deploy` behind an environment approval |
| **release** | SemVer release strategy and runbook, `/pre-release-audit` (11 dimensions, GO/NO-GO), `/release`, an operator-steps ledger, hotfix and rollback rules; an observability checklist, an incident issue template and a blameless review template |
| **hub** | One hub per project in `docs/hub/`, a static site with tabs: Product, Designs, System design, Workflows, QA, CI/CD, Security, Environment and Integrations. Design pages have four parts (Implemented, Accepted, Proposed, Decision log), and the losing options are deleted once you pick one. Diagrams use a dependency-free diagram kit and are stamped as verified against a commit. `/hub` proposes, decides, ships and publishes, to GitHub Pages, a private claude.ai artifact or both (`kit init --hub …`). Includes the design guide, with WCAG 2.1 AA as the minimum |
| **stack-node** | The first stack pack: a Node starter with no dependencies. Sets `make check`, `make test`, `make e2e` and `make dev`, with a small HTTP app, a unit test, an end-to-end test, `.nvmrc` and a lockfile, so all of them pass right after install |
| **stack-python** | A Python starter with no dependencies: the same four commands, a small HTTP app, `unittest` unit and end-to-end tests, `.python-version` and lockfiles. `make stack-install` creates `.venv`, and `make stack-lock` refreshes the lockfiles |

Run `bin/kit list` for the current set.

### The AI setup

| | Claude Code | GitHub Copilot |
|---|---|---|
| Instructions | `CLAUDE.md` | `.github/copilot-instructions.md`, `AGENTS.md` (identical copies) |
| Agents | `.claude/agents/` ✏️ | `.github/agents/*.agent.md` (generated) |
| Skills | `.claude/skills/` ✏️ | `.github/skills/` (generated) |
| Path-scoped rules | `.claude/rules/` ✏️ | `.github/instructions/*.instructions.md` (generated) |
| Guard hooks | `.claude/settings.json` | `.github/hooks/*.json` (same scripts) |
| MCP servers | `.mcp.json` | `.mcp.json` (CLI, VS Code) |

✏️ = the one place you edit. `make ai-sync` writes the rest, and the pre-commit hook refuses a
commit where they disagree.

**Third-party skills are installed from source, never copied.** `kit skills list` shows a short,
licence-checked catalog (Anthropic's and GitHub's skill repositories); `kit skills add <name>`
fetches the skill from its repository at a pinned commit and records where it came from.

**Just want the agents or the guards?** They are also a Claude Code plugin marketplace:

```text
/plugin marketplace add joresa/dev-kit
/plugin install devkit-guards@dev-kit
/plugin install devkit-team@dev-kit
```

### The hub

Every project gets one hub: the lifecycle, designs waiting for your decision, diagrams verified
against the code, and reference pages, all in one place, reviewed in PRs like code.

| Workflows tab | Designs tab |
|---|---|
| ![Workflows page of a generated hub](docs/images/hub-workflows.png) | ![Designs tab of a generated hub](docs/images/hub-designs.png) |

## Principles

- **Issue first.** Every change starts as an issue, and every branch carries its number.
- **The lane is earned.** Full lifecycle is the default. Lighter lanes need objective reasons.
- **Gates, not good intentions.** Hooks, guard tests and CI enforce the rules, and a refusal is
  the gate working. Nothing is skipped or disabled to get a green build.
- **One source of truth for humans and agents.** Every AI tool reads the same short instruction
  file. It holds the rules that always apply and names the file to read for each kind of work, and
  every slash command is also a plain procedure a person can follow.
- **Stack-neutral.** Packs call `make check`, `make test` and `make e2e`. Your project decides
  what those run.
- **Report faithfully.** Evidence (the CI run on the PR head SHA, the tests run) goes in the PR
  and on the issue.

## Commands

| Command | Does |
|---|---|
| `kit list` | Lists the available packs |
| `kit init <dir> --name … --repo owner/repo [--packs …] [--board N] [--owner @handle]` | Installs into a new or existing repository; `--owner` is the default code owner |
| `kit add <pack>` | Adds a pack (and its dependencies) to an installed project |
| `kit update` | Brings in newer pack files. Your edits are kept, and conflicts are written as `*.kit-new` |
| `kit doctor` | Checks tools, instruction sync, Copilot mirrors, placeholders and hooks, whether the default branch is protected on GitHub, and which day-one steps are still open |
| `kit skills list \| add \| update \| remove <name>` | Third-party skills, fetched from their repository at a pinned commit |
| `kit mcp list \| add <name>` | Adds MCP servers to `.mcp.json` (`kit init --mcp` does it at install) |

Inside an installed project the kit is one `make` target away: `make kit-doctor`,
`make kit-update` and `make kit-add pack=<name>` call `scripts/kit/kit`, which uses `KIT=<dir>`,
then a `../dev-kit` checkout, then a clone it fetches and keeps in `~/.cache/dev-kit`
(`make kit-update` takes the latest release from it). A teammate
who clones the project needs no kit checkout of their own.

Requirements: bash 4+, git, jq. macOS ships bash 3.2: run `brew install bash` once (Homebrew puts
it ahead of `/bin` on `PATH`); everyone who runs the project's `make` targets needs it, and
`kit doctor` checks it. The workflow pack also needs the GitHub CLI (`gh`); pack
scripts use Node 18+, which Claude Code already requires.

## Docs

- [How dev-kit works](docs/ARCHITECTURE.md): install, update and the contract between packs
- [Writing a pack](docs/PACK_AUTHORING.md)
- [Changelog](CHANGELOG.md)
- [Contributing](CONTRIBUTING.md)

## Roadmap

- More stacks (mobile), and fuller Node starters (web framework, database)
- `cicd-jenkins`: self-hosted CI with stage profiles and resource locks

## License

[MIT](LICENSE)
