## Testing & QA

- **The developer writes unit + integration tests (`make test`)** covering QA's acceptance scenarios
  before the PR opens; **QA writes the end-to-end specs (`make e2e`)** from the same scenarios,
  independently. Most tests belong low in the pyramid; E2E covers the main journeys.
- **Same PR, same docs (hard rule):** a change that adds, modifies or removes a scenario, use case or
  workflow updates the affected `docs/testing/modules/<module>.md` in the same PR. Run
  `make qa-docs-check` (also in the pre-push hook).
- **Scenario IDs are append-only.** Never renumber or reuse one; take the next with
  `make qa-next-id module=<id> type=BE|FE|E2E`, never "max + 1" from your checkout.
- **Before `QA in Progress`** an issue needs a merged E2E spec for its main acceptance scenarios and
  an updated module doc. Express-lane issues (no runtime surface) are exempt.
- **A test that is skipped, asserts nothing, or passes only by mocking the thing under test is not
  green.** Assert on the observable outcome.
- Read `.claude/rules/testing.md` before writing tests, and `.claude/rules/qa-docs.md` before
  touching scenarios or module docs. `/write-gherkin` and `/write-e2e` drive both; the QA role is
  `.claude/agents/qa-engineer.md`.
