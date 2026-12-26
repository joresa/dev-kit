---
description: Rules for QA module docs, Gherkin scenarios, scenario IDs and the gates before QA in Progress
paths:
  - "docs/testing/**"
  - "**/*.feature"
  - "e2e/**"
---

# QA docs rules

`docs/testing/QA_MASTER_PLAN.md` is the hub. `docs/testing/modules/<module>.md` holds each module's
detail in 8 mandatory sections (1 Surface Map · 2 Backend Scenarios · 3 Frontend Scenarios ·
4 End-to-End Workflows · 5 Gherkin Scenarios · 6 Test Steps · 7 Traceability · 8 Gaps & Removed).
`docs/testing/qa-module-registry.json` says which module owns each route, page, E2E spec and
`.feature` file.

## Sync rule (hard)

> **A change that adds, modifies or removes a scenario, use case or workflow updates the
> affected `docs/testing/modules/<module>.md` in the same PR.** Gherkin scenarios are mirrored
> verbatim (title + tags) into that doc's §5; an E2E spec gets a §7 traceability row; a new
> route, page, spec or feature file is assigned to a module in the registry.

A scenario recorded in only one place is a scenario half the toolchain cannot see.

- `/write-gherkin` writes the `.feature` file **and** mirrors §5, §6 and §7.
- `/write-e2e` reads the UI/source first, writes the spec, then adds the §7 row and registry entry.

## Scenario IDs

- Form: `<MODULE>-BE-nnn` (backend/API), `<MODULE>-FE-nnn` (UI), `<MODULE>-E2E-nnn` (workflow);
  `<MODULE>` is the registry id upper-cased, `nnn` three or more digits.
- **Append-only.** Never renumber or reuse an ID — specs, Gherkin tags and QA evidence cite it.
  A deleted scenario keeps its ID and gets a `REMOVED in #<issue>` row in §8.
- Take the next free number from the default branch **and** open PR branches, not only your
  checkout: `make qa-next-id module=<id> type=BE|FE|E2E` (fetches, then scans every remote branch).
  Two branches that both take "max + 1" from their own checkout collide silently on merge.

## Gates before `QA in Progress`

Express-lane issues with no runtime surface are exempt from both.

- **E2E gate:** a **merged** E2E spec covers the issue's main acceptance scenarios. A spec is not
  green when it is skipped, has no assertions, asserts only that a dialog closed or a page loaded, or
  passes only by mocking the thing under test. Assert on the observable outcome (persisted data, the
  API response, the rendered result).
- **QA docs gate:** the module doc is updated for every scenario, use case or workflow the issue
  touched.
- **Quote in the dev summary:** the spec file(s), the PR that merged them, and the module doc
  sections + scenario IDs added or changed — or state explicitly that no scenario changed.

## What `make qa-docs-check` enforces

Registry valid, docs exist, 8 sections in order, every configured route/page/spec/feature owned by
exactly one module, owned specs cited in §7, `.feature` scenarios mirrored into §5 with the same
tags, IDs well-formed and not defined twice, no doc citing a deleted spec or feature. It runs in the
pre-push hook.
