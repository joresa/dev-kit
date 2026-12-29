# Agent guards

> Managed by dev-kit (guards pack). What the hooks check before an AI agent runs a command or
> writes a file in {{PROJECT_NAME}}.

**A refusal is the gate working, not an obstacle.** Never retry a variant, split or encode the
command or value, or edit a hook to get through — stop and ask a human to run it.

## Shell commands — the tool guardian

| Denied | Asks a human first |
|---|---|
| Recursive `rm` of `/`, a system directory, `~`/`$HOME`, `.`, `..` or `*` | Force-pushing a feature branch (prefer `--force-with-lease origin <branch>`) |
| Force-pushing the default branch, or with no explicit branch, `--all` or `--mirror` | `git reset --hard`, `git clean -fdx` |
| `--no-verify` and one-shot `-c core.hooksPath=…` | Changing `core.hooksPath` |
| Piping a download into a shell | Deleting tags or remote refs |
| `chmod 777` | `gh repo delete`, `gh release delete` |
| `mkfs`, `dd of=/dev/…`, redirecting to a disk device, fork bombs | Publishing a package |

## File writes — the secret scanner

A recognisable credential (cloud key id, hosting/chat token, live payment key, private key block) is
denied. A JWT, or a quoted value assigned to a password/secret/token/API-key name, asks first. Read
secrets from the environment; use placeholders like `<your-api-key>` in examples. `*.example` files
and `fixtures/` directories are not scanned.

## Modes and limits

- `GUARD_MODE=warn` / `SECRET_SCAN_MODE=warn` only report on stderr (default `block`).
- Extra protected branches: `GUARD_PROTECTED_BRANCHES`.
- The same scripts (`.claude/hooks/tool-guardian.mjs`, `.claude/hooks/secret-scanner.mjs`) serve
  Claude Code and Copilot (`.github/hooks/guards.json`). Copilot cannot prompt, so what asks in
  Claude Code is denied there.
- Commands run from inside a program or a script file are not seen; the rules still apply to them.
- Test the hooks with `make guards-test`.
