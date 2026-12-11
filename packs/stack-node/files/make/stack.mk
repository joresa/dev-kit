# Node stack — managed by dev-kit (stack-node pack; `kit update` replaces this file).
#
# Sets the make contract to the npm scripts in package.json. A value the project sets in its
# Makefile wins, so change one command there, or change what the npm script runs.

ifeq ($(strip $(CHECK_CMD)),)
CHECK_CMD = npm run --silent check
endif
ifeq ($(strip $(TEST_CMD)),)
TEST_CMD = npm run --silent test
endif
ifeq ($(strip $(E2E_CMD)),)
E2E_CMD = npm run --silent e2e
endif
ifeq ($(strip $(DEV_CMD)),)
DEV_CMD = npm run dev
endif

.PHONY: stack-install

stack-install: ## Install the dependencies exactly as the lockfile says (npm ci)
	npm ci
