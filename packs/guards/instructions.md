## Agent guards

- **Shell commands and file writes are checked by hooks before they run.** Denied: a recursive
  delete of the root, home or whole working tree, a force-push to the default branch, skipping
  hooks, piping a download into a shell, writing a recognisable credential. Others, such as
  force-pushing a feature branch or `git reset --hard`, ask a human first. The full list, the modes
  and the limits: `docs/development/AGENT_GUARDS.md`.
- **Never retry a variant, split or encode the command or value, or edit a hook to get through** —
  stop and ask a human to run it. The rules also apply to commands inside a script or program,
  which the hooks cannot see.
- Read secrets from the environment; use placeholders like `<your-api-key>` in examples.
