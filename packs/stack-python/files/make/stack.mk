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

# The interpreter .python-version names, for the two targets below; empty when it is not installed.
STACK_PYTHON_PIN = $(shell cut -d. -f1,2 .python-version)
STACK_BASE_PYTHON = $(shell for p in python$(STACK_PYTHON_PIN) python3; do \
	"$$p" -c 'import sys; sys.exit("%d.%d" % sys.version_info[:2] != "$(STACK_PYTHON_PIN)")' 2>/dev/null \
	&& echo "$$p" && break; done)

.PHONY: stack-install stack-lock stack-python-found

stack-python-found:
	@if [ -z "$(STACK_BASE_PYTHON)" ]; then \
	  echo "Python $(STACK_PYTHON_PIN) not found: install it, or change .python-version"; exit 1; fi

stack-install: stack-python-found ## Recreate .venv with exactly what the lockfiles say
	$(STACK_BASE_PYTHON) -m venv --clear .venv
	.venv/bin/python -m pip install -r requirements.txt -r requirements-dev.txt
	@git check-ignore -q src/app/__pycache__/x.pyc || \
	  echo "Add these lines to .gitignore: .venv/ .venv-lock/ __pycache__/ *.egg-info/"

# pip-tools has its own environment, so .venv holds only what the lockfiles list.
stack-lock: stack-python-found ## Refresh requirements.txt and requirements-dev.txt from pyproject.toml
	@for f in requirements.txt requirements-dev.txt; do \
	  if [ -s $$f ] && ! grep -qE 'pip-compile|make stack-lock' $$f; then \
	    echo "$$f was written by hand: move its entries into pyproject.toml, delete it, then run this again"; exit 1; fi; done
	$(STACK_BASE_PYTHON) -m venv .venv-lock
	.venv-lock/bin/python -m pip install --quiet pip-tools
	CUSTOM_COMPILE_COMMAND="make stack-lock" .venv-lock/bin/python -m piptools compile --quiet --strip-extras --output-file requirements.txt pyproject.toml
	CUSTOM_COMPILE_COMMAND="make stack-lock" .venv-lock/bin/python -m piptools compile --quiet --strip-extras --extra dev --constraint requirements.txt --output-file requirements-dev.txt pyproject.toml
