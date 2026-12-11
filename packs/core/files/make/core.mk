# dev-kit core targets — managed by dev-kit (`kit update` replaces this file).

.PHONY: help check test e2e dev services-up services-down deploy instructions-sync ai-sync ai-sync-check ai-sync-test kit-doctor kit-update kit-add

# Shown when one of the three commands is not set: what setting them by hand looks like.
KIT_CMD_EXAMPLE = Example, in Makefile:  CHECK_CMD = ./scripts/lint.sh   TEST_CMD = ./scripts/test.sh   E2E_CMD = ./scripts/e2e.sh   (stack packs: make kit-add pack=<name>)

help: ## List make targets, grouped by pack (project targets first)
	@for f in $(MAKEFILE_LIST); do \
	  n=$$(basename "$$f" .mk); [ "$$f" = Makefile ] && n=project; \
	  grep -hE '^[a-zA-Z0-9_-]+:.*?## ' "$$f" | sort -u \
	    | awk -v h="$$n" 'BEGIN {FS = ":.*?## "} NR == 1 {printf "\n\033[1m%s\033[0m\n", h} {printf "  \033[36m%-22s\033[0m %s\n", $$1, $$2}'; \
	done

check: ## Lint + typecheck (CHECK_CMD) — run before every commit
	@if [ -z "$(CHECK_CMD)" ]; then echo "CHECK_CMD is not set — define it in Makefile or install a stack pack"; echo "$(KIT_CMD_EXAMPLE)"; exit 1; fi
	$(CHECK_CMD)

test: ## Unit + integration tests (TEST_CMD)
	@if [ -z "$(TEST_CMD)" ]; then echo "TEST_CMD is not set — define it in Makefile or install a stack pack"; echo "$(KIT_CMD_EXAMPLE)"; exit 1; fi
	$(TEST_CMD)

e2e: ## End-to-end tests (E2E_CMD)
	@if [ -z "$(E2E_CMD)" ]; then echo "E2E_CMD is not set — define it in Makefile or install a stack pack"; echo "$(KIT_CMD_EXAMPLE)"; exit 1; fi
	$(E2E_CMD)

dev: ## Run the project locally (DEV_CMD)
	@if [ -z "$(DEV_CMD)" ]; then echo "DEV_CMD is not set — define it in Makefile or install a stack pack"; exit 1; fi
	$(DEV_CMD)

# A project without services is a valid project, and CI calls these two before and after e2e,
# so an unset command is said out loud and is not a failure.
services-up: ## Start what the project depends on locally: database, queue, … (SERVICES_UP_CMD)
	@if [ -z "$(SERVICES_UP_CMD)" ]; then echo "SERVICES_UP_CMD is not set — no services to start (define it in Makefile or install a stack pack)"; fi
	$(SERVICES_UP_CMD)

services-down: ## Stop the local services (SERVICES_DOWN_CMD)
	@if [ -z "$(SERVICES_DOWN_CMD)" ]; then echo "SERVICES_DOWN_CMD is not set — no services to stop (define it in Makefile or install a stack pack)"; fi
	$(SERVICES_DOWN_CMD)

# Changes shared state, so it never guesses: the environment is always named. DEPLOY_CMD reads
# DEPLOY_ENV and DEPLOY_VERSION; CI (the deploy workflow) and a laptop run the same command.
deploy: ## Deploy (DEPLOY_CMD): make deploy env=<environment> [version=<tag>]
	@if [ -z "$(DEPLOY_CMD)" ]; then echo "DEPLOY_CMD is not set — define it in Makefile (it reads DEPLOY_ENV and DEPLOY_VERSION)"; exit 1; fi
	@if [ -z "$(env)" ]; then echo "usage: make deploy env=<environment> [version=<tag>]"; exit 1; fi
	export DEPLOY_ENV="$(env)" DEPLOY_VERSION="$(version)"; $(DEPLOY_CMD)

instructions-sync: ## Copy CLAUDE.md to .github/copilot-instructions.md and AGENTS.md
	@mkdir -p .github
	@cp CLAUDE.md .github/copilot-instructions.md && cp CLAUDE.md AGENTS.md
	@echo "✅ AI instruction files in sync"

ai-sync: ## Mirror .claude/ agents, skills and rules for Copilot (.github/agents, skills, instructions)
	@node scripts/kit/core-ai-sync.mjs

ai-sync-check: ## Fail if the Copilot copies of .claude/ agents, skills or rules are out of date
	@node scripts/kit/core-ai-sync.mjs --check

ai-sync-test: ## Run the ai-sync generator's tests
	@node --test scripts/kit/core-ai-sync.test.mjs

# scripts/kit/kit finds the kit: KIT=<dir>, then ../dev-kit, then a cached clone it fetches itself.
kit-doctor: ## Check the dev-kit install
	@scripts/kit/kit doctor

kit-update: ## Pull newer pack files from dev-kit (local edits are kept)
	@scripts/kit/kit update

kit-add: ## Add packs to this project (pack=<name>[,<name>])
	@if [ -z "$(pack)" ]; then echo "usage: make kit-add pack=<name>[,<name>]"; exit 1; fi
	@scripts/kit/kit add "$(pack)"
