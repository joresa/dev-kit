---
description: Add a new AI team role (a Claude Code subagent, mirrored for Copilot). Usage: /new-agent <name> — <role and when to use it> — <what it must never do>
---

Add a new agent for {{PROJECT_NAME}} based on: $ARGUMENTS

## Instructions

1. **Parse:** agent name (kebab-case, e.g. `data-engineer`), the role, when to use it, its red lines.
2. **Check for overlap:** `ls .claude/agents/` and read the descriptions. Extend an existing agent
   rather than adding a near-duplicate — two agents whose descriptions overlap get picked at random.
   Names installed by dev-kit are replaced by `kit update`; a project agent must use a name no pack uses.
3. **Decide its tools and model:**
   - Reviewer or advisor → read-only: `tools: Read, Grep, Glob, Bash` (no `Edit`/`Write`), so it reports and never patches.
   - Writer (code, docs, content) → omit `tools` to inherit everything.
   - `model:` `opus` for deep trade-off reasoning (architecture, security), `sonnet` for most work,
     `haiku` for quick mechanical tasks.
4. **Write** `.claude/agents/<name>.md` in the format below. If it needs a body of domain knowledge,
   put that in a skill (`/new-skill`) and have the agent load it — keep the agent about *behaviour*.
5. **List it** in the project section of `CLAUDE.md` (one line: name — when to use it), and if it owns
   a lifecycle stage, say which.
6. **Mirror and check:** `make ai-sync` (writes the Copilot copy under `.github/agents/` — never edit
   that copy), then `make check`.
7. Show the user the file and one example prompt that should route to it.

---

## Agent file format

```markdown
---
name: <name>
description: <Role> for {{PROJECT_NAME}}. Use when <concrete situations, comma-separated>. <What it does NOT do.>
model: sonnet
---

# <Role> — {{PROJECT_NAME}}

## GitHub API rule
`git` for repo operations, `gh` CLI for GitHub, `--body-file` for comments; never GitHub MCP tools.

## You DO
- <responsibility>

## You DON'T (delegate instead)
- <thing> → <other agent>

## Procedure
1. <step — a command, a file to read, a decision with its criteria>

## Output
<template for its comment or report; agent comments on issues use the project's agent comment format>

## Rules
- <rule — and the one-line reason>
```

## Rules
- `name` equals the file name. `description` is one line and says **when** to use the agent — it is
  what routing reads.
- Frontmatter values on single lines; use only the template placeholders the kit's own files already use.
- A rule the agent enforces that applies whatever the task is also one line in `CLAUDE.md`; for the
  rest, `CLAUDE.md` names the agent's file and when to read it — not every tool loads agents.
