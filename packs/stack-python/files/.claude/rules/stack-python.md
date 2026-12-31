---
description: Python stack - make targets, layout, dependencies, tests and the Python version
paths:
  - "**/*.py"
  - "pyproject.toml"
  - "requirements*.txt"
  - ".python-version"
  - "make/stack.mk"
---

# Python stack rules

The starter has **no dependencies**, so every command passes on a fresh clone. It is a floor to
build on, not a framework choice.

| Make target | What it is today |
|---|---|
| `make check` | `compileall` on `src`, `tests` and `e2e`: a syntax check, not a linter |
| `make test` | `unittest` on `tests/`: unit tests, no network |
| `make e2e` | `unittest` on `e2e/`: starts the real server on a free port |
| `make dev` | `python -m app.server`, on `PORT` (default 8000) |
| `make stack-install` | Recreates `.venv` with exactly what the lockfiles say |
| `make stack-lock` | Refreshes the lockfiles from `pyproject.toml` |

- **`.venv` is used when it exists**, else the `python3` on `PATH`. In a `Makefile` command, write
  `$(STACK_PYTHON)` to get the same one: `CHECK_CMD = $(STACK_PYTHON) -m ruff check .`
- **Keep logic out of `src/app/server.py`**, so unit tests stay fast and the end-to-end tests
  exercise the real server.
- **A test file is named `test_*.py`, and every test subfolder needs an `__init__.py`.** `unittest`
  skips a folder without one and still passes.
- **Dependencies** are declared in `pyproject.toml`: `dependencies` for what the app needs, the
  `dev` extra for tools. Then run `make stack-lock` and `make stack-install`. Never edit
  `requirements.txt` or `requirements-dev.txt` by hand: the next lock overwrites them.
- **Python version:** `.python-version` is the one place it is written. CI reads it, and the two
  `stack-` targets refuse another version, because a lockfile is only right for the version that
  made it.
- **A new environment variable** (starting with `PORT`, if the project sets it) goes into
  `.env.example` in the same pull request.
