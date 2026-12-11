# {{PROJECT_NAME}} — Makefile
#
# This file belongs to the project (dev-kit installs it once and never touches it again).
# Kit targets live in make/*.mk and are updated by `kit update`.
#
# The three commands every pack relies on. Set them for your stack
# (a stack pack sets them for you in make/stack.mk):
#   CHECK_CMD  — lint + typecheck, fast, run before every commit
#   TEST_CMD   — unit + integration tests
#   E2E_CMD    — end-to-end tests
CHECK_CMD ?=
TEST_CMD  ?=
E2E_CMD   ?=

# Running the project locally. Optional: `make dev` says when it is not set, and the two
# services targets do nothing when the project has no services.
#   DEV_CMD            — run the app for development                    (make dev)
#   SERVICES_UP_CMD    — start what it depends on: database, queue, …   (make services-up)
#   SERVICES_DOWN_CMD  — stop them                                      (make services-down)
DEV_CMD           ?=
SERVICES_UP_CMD   ?=
SERVICES_DOWN_CMD ?=

# Deploying. Optional: `make deploy env=<environment> [version=<tag>]` runs it with DEPLOY_ENV
# and DEPLOY_VERSION set, and says when it is not set.
DEPLOY_CMD ?=

.DEFAULT_GOAL := help
-include make/*.mk

# ---- project targets below -------------------------------------------------
