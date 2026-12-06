# dev-kit core targets — managed by dev-kit (`kit update` replaces this file).

.PHONY: help check test e2e instructions-sync ai-sync ai-sync-check ai-sync-test kit-doctor

help: ## List make targets, grouped by pack (project targets first)
	@for f in $(MAKEFILE_LIST); do \
	  n=$$(basename "$$f" .mk); [ "$$f" = Makefile ] && n=project; \
	  grep -hE '^[a-zA-Z0-9_-]+:.*?## ' "$$f" | sort -u \
	    | awk -v h="$$n" 'BEGIN {FS = ":.*?## "} NR == 1 {printf "\n\033[1m%s\033[0m\n", h} {printf "  \033[36m%-22s\033[0m %s\n", $$1, $$2}'; \
	done

check: ## Lint + typecheck (CHECK_CMD) — run before every commit
	@if [ -z "$(CHECK_CMD)" ]; then echo "CHECK_CMD is not set — define it in Makefile or install a stack pack"; exit 1; fi
	$(CHECK_CMD)

test: ## Unit + integration tests (TEST_CMD)
	@if [ -z "$(TEST_CMD)" ]; then echo "TEST_CMD is not set — define it in Makefile or install a stack pack"; exit 1; fi
	$(TEST_CMD)

e2e: ## End-to-end tests (E2E_CMD)
	@if [ -z "$(E2E_CMD)" ]; then echo "E2E_CMD is not set — define it in Makefile or install a stack pack"; exit 1; fi
	$(E2E_CMD)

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

kit-doctor: ## Check the dev-kit install (needs the kit checkout: KIT=../dev-kit)
	@$(or $(KIT),../dev-kit)/bin/kit doctor --project .
