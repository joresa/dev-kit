---
description: Rules for agents, skills, commands, path-scoped rules and MCP servers
paths:
  - ".claude/**"
  - ".github/agents/**"
  - ".github/skills/**"
  - ".github/instructions/**"
  - ".mcp.json"
---

# AI setup rules

- **Author once, under `.claude/`.** Agents (`.claude/agents/`), skills
  (`.claude/skills/<name>/SKILL.md`) and path-scoped rules (`.claude/rules/*.md`, `paths:`) are the
  sources. `make ai-sync` writes the Copilot copies (`.github/agents/*.agent.md`, `.github/skills/`,
  `.github/instructions/*.instructions.md`), and the pre-commit hook refuses a commit where they are
  stale.
- **Never edit a generated copy** — the next sync overwrites it.
- **Third-party skills are installed from their source** at a pinned commit with
  `kit skills add <name>`, never pasted in: a pasted copy has no provenance and is never updated.
- **MCP servers live in `.mcp.json`** (read by Claude Code, Copilot CLI and VS Code). Secrets in it
  are `${VAR}` references, never values.
- **`CLAUDE.md` is read in every session, so keep it short.** A rule that applies whatever the task
  goes in its project section. A rule for one kind of file goes in `.claude/rules/`, and a procedure
  in a command or a skill, with one line in `CLAUDE.md` that names the file: not every tool loads
  a rule or a skill by itself.
