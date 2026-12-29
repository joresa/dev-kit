## Extra team roles (agents pack)

- **devops-engineer** — deploys, CI, env vars and secrets, health checks, rollback, a new provider.
  Its rules are in `.claude/skills/devops/SKILL.md`; read it before any of that work.
- **security-expert** — threat models, auth and secrets review, dependency risk; pairs with
  `/security-review`. Read-only: reports, never edits.
- **domain-specialist** — writes or fact-checks content about the business domain (a template the
  project fills in, with the `domain-content` skill).
- Add a role or a skill with `/new-agent` and `/new-skill`.
