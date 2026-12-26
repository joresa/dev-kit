# Python stack — managed by dev-kit (stack-python pack; `kit update` replaces this file).
#
# Sets the make contract. A value the project sets in its Makefile wins, so change a command
# there, for example:  CHECK_CMD = $(STACK_PYTHON) -m ruff check .

# The virtual environment when there is one (`make stack-install`), else the python3 on PATH.
STACK_PYTHON = $(if $(wildcard .venv/bin/python),.venv/bin/python,python3)

ifeq ($(strip $(CHECK_CMD)),)
CHECK_CMD = $(STACK_PYTHON) -m compileall -q src tests e2e
endif
ifeq ($(strip $(TEST_CMD)),)
TEST_CMD = PYTHONPATH=src $(STACK_PYTHON) -m unittest discover -s tests
endif
ifeq ($(strip $(E2E_CMD)),)
E2E_CMD = PYTHONPATH=src $(STACK_PYTHON) -m unittest discover -s e2e
endif
ifeq ($(strip $(DEV_CMD)),)
DEV_CMD = PYTHONPATH=src $(STACK_PYTHON) -m app.server
endif

.PHONY: stack-install stack-lock

stack-install: ## Create .venv and install exactly what the lockfiles say
	python3 -m venv .venv
	.venv/bin/python -m pip install -r requirements.txt -r requirements-dev.txt

stack-lock: ## Refresh requirements.txt and requirements-dev.txt from pyproject.toml
	python3 -m venv .venv
	.venv/bin/python -m pip install --quiet pip-tools
	.venv/bin/python -m piptools compile --quiet --strip-extras --output-file requirements.txt pyproject.toml
	.venv/bin/python -m piptools compile --quiet --strip-extras --extra dev --constraint requirements.txt --output-file requirements-dev.txt pyproject.toml
