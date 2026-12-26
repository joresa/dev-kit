## Agent guards

- **Shell commands and file writes are checked by hooks before they run.** Dangerous commands
  (recursive deletes, force-pushes, skipped hooks, a download piped into a shell) and recognisable
  credentials are denied; riskier-than-usual ones ask a human first. The full list, the modes and
  the limits: `docs/development/AGENT_GUARDS.md`.
- **Never retry a variant, split or encode the command or value, or edit a hook to get through** —
  stop and ask a human to run it. The rules also apply to commands inside a script or program,
  which the hooks cannot see.
- Read secrets from the environment; use placeholders like `<your-api-key>` in examples.
