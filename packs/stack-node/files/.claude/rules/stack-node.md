---
description: Rules for the Node starter - npm scripts, layout, Node version and dependencies
paths:
  - "package.json"
  - "package-lock.json"
  - ".nvmrc"
  - "src/**"
  - "test/**"
  - "e2e/**"
  - "scripts/*.mjs"
---

# Node stack rules

The `stack-node` pack installs a starter with **no dependencies**, so every command passes on a fresh
clone. It is a floor to build on, not a framework choice.

| Make target | Runs | What the starter ships |
|---|---|---|
| `make check` | `npm run check` | `scripts/check.mjs`: a syntax check of every `.js` / `.mjs` / `.cjs` file |
| `make test` | `npm run test` | `node --test` on `test/*.test.mjs`: unit tests, no network |
| `make e2e` | `npm run e2e` | `node --test` on `e2e/*.test.mjs`: starts the real server on a free port |
| `make dev` | `npm run dev` | `node --watch src/server.mjs`, on `PORT` (default 3000) |

- **Change what a command does in `package.json`**, not in `make/stack.mk` (the kit replaces that
  file on update). When a linter or a type checker is added, the `check` script runs them.
- **`src/app.mjs` holds the logic and never opens a port**; `src/server.mjs` does. Keep that
  split, so unit tests stay fast and the end-to-end tests exercise the real server.
- **Node version:** `.nvmrc` is the one place it is written; CI reads it.
- **Dependencies:** add them with `npm install <name>`, and commit `package-lock.json` in the same
  pull request. CI installs with `npm ci`, which fails when the lockfile and `package.json` disagree.
- **A new environment variable** (starting with `PORT`, if the project sets it) goes into
  `.env.example` in the same pull request.
