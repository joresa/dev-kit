## Stack: Python

A starter with **no dependencies** (`stack-python` pack): `make check` compiles every file (a
syntax check), `make test` and `make e2e` run `unittest` on `tests/` and `e2e/`, `make dev` serves
on `PORT` (default 8000).

- **Change a command in the `Makefile`** (`CHECK_CMD = …`), not in `make/stack.mk`, which the kit
  replaces on update. When a linter or a type checker is added, `CHECK_CMD` runs it.
- **`src/app/main.py` holds the logic and never opens a port**; `src/app/server.py` does. Unit
  tests stay fast and the end-to-end tests exercise the real server.
- **Dependencies:** declare them in `pyproject.toml` (development tools in the `dev` extra), run
  `make stack-lock`, then `make stack-install`, and commit both `requirements*.txt` lockfiles in
  the same pull request. The make targets use `.venv` when it exists, else `python3`.
- **Python version:** `.python-version` is the one place it is written; CI reads it.
