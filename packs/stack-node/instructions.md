## Stack: Node

- `make check`, `make test`, `make e2e` and `make dev` run the npm scripts of the same name.
  **Change what a command does in `package.json`**, not in `make/stack.mk` (`kit update` replaces it).
- `src/app.mjs` holds the logic and never opens a port; `src/server.mjs` does.
- Add a dependency with `npm install <name>` and commit `package-lock.json` in the same PR.
- What each script runs today, and the rules for this layout: `.claude/rules/stack-node.md`.
