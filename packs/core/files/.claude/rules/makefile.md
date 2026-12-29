---
description: Rules for the Makefile and make/*.mk fragments
paths:
  - "Makefile"
  - "make/**"
  - "**/*.mk"
---

# Makefile rules

- Recipes are indented with a **tab**, never spaces; make fails on spaces with "missing separator".
- Every public target has a `## description` on its line so `make help` lists it.
- Declare every target that is not a file in `.PHONY`, or a file with the same name silences it.
- `make check`, `make test` and `make e2e` run `CHECK_CMD`, `TEST_CMD` and `E2E_CMD`. Change
  those variables; never put stack commands in the targets themselves, so every procedure stays
  the same in every stack.
- Each command is set once, in `Makefile` or by a stack pack.
- `make services-up` starts what the project depends on (database, queue, …), `make dev` runs the
  app and `make services-down` stops the services. They run `SERVICES_UP_CMD`, `DEV_CMD` and
  `SERVICES_DOWN_CMD` the same way. Agents use these targets too, never a hand-typed start command,
  so a local run and CI start the same things. An unset services command is a no-op, because CI calls those
  targets around `make e2e` in every project.
- `make deploy env=<environment> [version=<tag>]` runs `DEPLOY_CMD` with `DEPLOY_ENV` and
  `DEPLOY_VERSION` set. It refuses to run without `env=`: a deploy never guesses its target.
- Pack targets live in `make/<pack>.mk` and are prefixed with the pack name so they cannot clash.
  Files in `make/` that dev-kit installs are replaced by `kit update`; put project targets in
  `Makefile` or a `make/project.mk` of your own.
- Prefix a recipe line with `@` only when its output is noise; a failing command must still print
  what it ran.
- Use `$(MAKE)` for recursive calls and `$$` for a literal `$` in a recipe.
- Targets that change shared state (deploys, data, releases) ask for an explicit variable
  (`make release version=1.2.3`) instead of guessing.
