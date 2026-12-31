## Stack: Python

- Change what `make check`, `make test`, `make e2e` or `make dev` runs in the `Makefile`
  (`CHECK_CMD = …`), not in `make/stack.mk`, which the kit replaces on update.
- `src/app/main.py` holds the logic and never opens a port; `src/app/server.py` does.
- After a dependency change, run `make stack-lock` and commit both `requirements*.txt` lockfiles
  in the same pull request.
- Targets, dependencies, test layout and the Python version: `.claude/rules/stack-python.md`.
