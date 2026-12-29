# How dev-kit works

dev-kit is a **kit of packs**, not a project template you fork. A template is copied once and
then drifts; a kit is installed, recorded and updated.

```mermaid
flowchart LR
  subgraph kit["dev-kit (this repo)"]
    CLI["bin/kit"]
    P1["packs/core"]
    P2["packs/workflow"]
    P3["packs/testing"]
    P4["packs/…"]
  end
  subgraph project["your project"]
    L[".kit/kit.json<br/>packs · vars · file checksums"]
    I["CLAUDE.md = AGENTS.md =<br/>.github/copilot-instructions.md"]
    F[".claude/ · .github/ · docs/ · scripts/kit/ · make/"]
  end
  CLI -- "init / add / update" --> project
  P1 & P2 & P3 & P4 --> CLI
```

## What `kit init` does

1. **Resolves packs.** `core` is always installed; each pack's `requires` is installed before it.
2. **Writes `.kit/kit.json`** — kit version and commit, the pack list, the project variables
   (`PROJECT_NAME`, `GITHUB_REPO`, `DEFAULT_BRANCH`, `BOARD_NUMBER`, …) and a checksum per
   installed file.
3. **Copies `packs/<pack>/files/`** into the project, replacing `{{VARIABLES}}`.
4. **Composes the AI instructions.** Each pack's `instructions.md` becomes a marked section of
   `CLAUDE.md`; the same text is written to `.github/copilot-instructions.md` and `AGENTS.md`, so
   Claude Code, GitHub Copilot and other agents all read the same rules. Text after the last
   marker belongs to the project. The file holds only the rules that apply all the time, and names
   the rule, command or doc to read for one kind of work.
5. **Merges `.claude/settings.json`** — permission allow/deny lists and hooks from every pack,
   plus anything the project already had.
6. **Activates git hooks** — `git config core.hooksPath .githooks`.
7. **Mirrors the AI setup for Copilot** — `make ai-sync` (below).
8. **Prints the day-one steps** from each installed pack's `first-steps.json` and writes the
   same list to `docs/FIRST_STEPS.md`. `kit doctor` marks each step done or open.
9. **Optional:** `--mcp a,b` adds MCP servers to `.mcp.json`; `--skills a,b` installs
   third-party skills from their source.

## One AI setup for Claude Code and Copilot

Agents, skills and path-scoped rules are written once, in Claude Code's format, under `.claude/`.
`scripts/kit/core-ai-sync.mjs` (`make ai-sync`, also run by `kit init/add/update`) writes the
Copilot copies, and the pre-commit hook runs it with `--check`:

| Source (edit this) | Copilot copy (generated) | Conversion |
|---|---|---|
| `.claude/agents/<name>.md` | `.github/agents/<name>.agent.md` | frontmatter reduced to `name`, `description` (Claude tool and model names mean nothing to Copilot) |
| `.claude/skills/<name>/**` | `.github/skills/<name>/**` | whole folder; `SKILL.md` keeps `name`, `description`, `license`, `metadata` |
| `.claude/rules/**/<name>.md` (`paths:`) | `.github/instructions/<name>.instructions.md` | `paths` → `applyTo` |

Copilot's cloud agent, code review and VS Code read the `.github/` folders; Copilot CLI also reads
`.claude/`, and keeps the first copy of a skill it finds. Generated paths are listed in
`.github/.ai-sync.json`: a deleted source removes its copy, and a file the project wrote by hand
is never overwritten. Slash commands stay in `.claude/commands/` (Copilot CLI reads them as skills;
every other tool follows them as written procedures).

Hooks cannot be converted mechanically (the two tools send different JSON), so each guard pack
ships one Node script that understands both payloads, registered in `.claude/settings.json` and
in `.github/hooks/<pack>.json`.

**MCP.** `.mcp.json` (`mcpServers`) is read by Claude Code, Copilot CLI and VS Code. Secrets are
`${VAR}` references, never values. Copilot's cloud agent takes MCP servers from the repository's
settings instead — copy the entries there by hand, with `COPILOT_MCP_`-prefixed secrets.

**Third-party skills come from source.** `catalog/skills.json` names each skill's repository,
folder, licence and a pinned commit; nothing is copied into dev-kit. `kit skills add <name>`
fetches that commit, copies the folder (and the repository's licence when the folder has none) to
`.claude/skills/<name>/`, and records the source and a checksum in `.kit/kit.json`.
`kit skills update` refuses to overwrite local edits without `--force`.

**Plugins.** The parts that work without the rest of the kit (the guard hooks and the agent
team) are also published as a Claude Code plugin marketplace: `.claude-plugin/marketplace.json`
plus `plugins/`, generated from the packs by `tools/build-plugins.sh` (the tests fail if they
drift).

## Updating without losing local edits

`kit update` re-renders every kit-owned file and compares three checksums:

| Project file equals… | Result |
|---|---|
| the new kit version | nothing to do |
| the version recorded at install (unchanged locally) | replaced with the new version |
| neither, and the kit file is unchanged | kept — it is a local edit, nothing new to offer |
| neither, and the kit file changed | kept; new version written as `<file>.kit-new` to merge by hand |

Files listed in a pack's `seedOnly` (the roadmap, the ops ledger, the `Makefile`, and the project's
own `README.md`, `.env.example`, `SECURITY.md`, `.github/CODEOWNERS` and ADR index) are installed
once and then belong to the project. One that already exists is never touched, at `init` included.

## Reaching the kit from a project

A project does not contain the kit, only what the kit wrote. `scripts/kit/kit` (core pack) finds
it: `KIT=<dir>`, then `../dev-kit`, then a clone of the kit's repository kept in
`~/.cache/dev-kit`. From the cache, `update` checks out the latest release (tag `vX.Y.Z`), or the
newest commit when there is no release or the project is already newer; every other command checks
out the commit recorded in `.kit/kit.json`, so the kit that checks a project is the kit that wrote
it. `make kit-doctor`, `make kit-update` and `make kit-add pack=…` go through it. `KIT_REPO` names
another repository to clone from (a fork), `KIT_CACHE` another place to keep it.

## The contract that keeps packs independent

Packs never assume a stack. They call **`make check`**, **`make test`** and **`make e2e`**, and
each project sets what those run (`CHECK_CMD`, `TEST_CMD`, `E2E_CMD`). Board statuses are
resolved **by name** at run time, so no GitHub IDs are ever written into a file. Full rules:
[PACK_AUTHORING.md](PACK_AUTHORING.md).

## Why one repo of packs and not one repo per concern

The concerns depend on each other: the workflow runs the tests, waits for CI and follows the
release rules. Separate repos would need releasing in lock-step and would let a project combine
incompatible versions. One kit has one version; a project still installs only the packs it needs.
