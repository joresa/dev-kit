---
description: Add a new skill (a folder of instructions and references an agent loads when a task matches), mirrored for Copilot. Usage: /new-skill <name> — <what it covers> — <when to use it>
---

Add a new skill for {{PROJECT_NAME}} based on: $ARGUMENTS

## Instructions

1. **Third-party skill?** If the skill already exists upstream, install it from source:
   `kit skills add <name>` — it records the source and a pinned commit so `kit update` can refresh it.
   Never copy a third-party skill in by hand (no provenance, never updated). Stop here.
2. **Parse:** skill name — lowercase letters, digits and hyphens, at most 64 characters; what it
   covers; when it should load.
3. **Check for overlap:** `ls .claude/skills/` — extend an existing skill rather than adding a near-duplicate.
4. **Create the folder** `.claude/skills/<name>/` (the folder name **must** equal `name:`) with:
   - `SKILL.md` — frontmatter below, then the rules that always hold, a table pointing to references,
     and a short checklist. **Under 500 lines**; aim for far less.
   - `references/<topic>.md` — the detailed procedures, one topic per file, linked from `SKILL.md`
     with relative links. They are read only when needed, so detail costs nothing until then.
5. **Write the description well:** what the skill covers **and when to use it**, in one line, at most
   1024 characters. It is the only part read before the skill loads — a vague description means the
   skill never loads.
6. **Wire it:** name the skill in the agent(s) that should load it ("Load the `<name>` skill before
   you act"), and add one line to the project section of `CLAUDE.md` that names the file and when to
   read it — tools that cannot load skills find it only there.
7. **Mirror and check:** `make ai-sync` (writes the Copilot copy under `.github/skills/` — never edit
   that copy), then `make check`.
8. Show the user the tree and one task that should trigger the skill.

---

## SKILL.md format

```markdown
---
name: <name>
description: "<What it covers>. Use when <situations>."
---

# <Title> — {{PROJECT_NAME}}

| Task | Read |
|---|---|
| <task> | [references/<topic>.md](references/<topic>.md) |

## Rules that always hold
1. <rule> — <one-line why>

## Checklist
- [ ] <check>
```

## Rules
- Frontmatter values on single lines; quote the description if it contains a colon.
- Stack-specific facts belong in the skill; only a rule that applies whatever the task belongs in `CLAUDE.md`.
- No secrets, hostnames or account IDs in a skill — it is copied into every tool's config.
