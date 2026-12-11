---
description: Write an end-to-end spec for a feature from its QA module doc, after reading the UI source. Usage: /write-e2e <feature> — <page/component paths> — <what to test>
---

Write an end-to-end spec for: $ARGUMENTS

> Any agent can follow this file step by step; `$ARGUMENTS` is the text after the command.
> The E2E framework is whatever `make e2e` runs in this project. Examples below use
> Playwright syntax only as an illustration — translate them to the project's framework.

**Golden rule: never write a selector without first reading the source of the element it targets.**

## Steps

1. **Read the module doc** — resolve the module in `docs/testing/qa-module-registry.json`, then
   read `docs/testing/modules/<module>.md`. §4 workflows and §6 test steps are the specification:
   scenario IDs, concrete values, assertions. If the scenario is not there, add it to §3/§4 and
   §6 first (take an ID with `make qa-next-id`) — do not invent coverage the doc does not describe.
2. **Read the UI source** for every page and component in `$ARGUMENTS`: roles, accessible names,
   labels, test ids, the text actually rendered, and what happens on submit and on error.
3. **Find existing helpers** (sign-in, seeding, API clients) in the E2E folder and reuse them.
4. **Pick selectors** in this order and stop at the first that is stable and unique:

   | Priority | Selector | Example (Playwright) |
   |---|---|---|
   | 1 | Role + accessible name | `page.getByRole('button', { name: 'Save' })` |
   | 2 | Label | `page.getByLabel('Email')` |
   | 3 | Test id | `page.getByTestId('order-total')` |
   | 4 | Visible text | `page.getByText('No orders yet')` |

   Scope to a unique container when a control repeats (`dialog.getByRole(…)`). If nothing stable
   exists, add an accessible name, a `<label>`, or a test id to the component — that also
   improves accessibility. Never select by styling classes or DOM position.
5. **Write the spec**:
   - Scenario ID in each test title: `ORDERS-FE-007 — create an order from the dialog`.
   - **No fixed sleeps.** Wait on an observable condition (an assertion that retries, a response,
     a URL change).
   - **Deterministic data.** Create what the test needs through the API or a seed helper, with
     unique names (e.g. a run id suffix); never depend on another spec, on test order, or on
     data someone may have changed by hand. Clean up or use isolated data.
   - **Assert the outcome**, not the motion: the persisted record, the API response, the
     rendered value after a reload — not merely that a dialog closed.
   - Cover the error path for each happy path (validation message, server error surfaced).
   - Never mock the thing under test. A spec that is skipped, has no assertions, or only passes
     because the behaviour is stubbed is not coverage.
6. **Run it** — `make services-up` first when the project has services (CI does the same), then
   the single spec, then `make e2e`; `make services-down` when done. Record the exact command and whether it
   ran headless. Fix flakiness at the cause; never add retries or sleeps to hide it.
7. **Update the QA docs — mandatory:**
   - add the spec path to the module's `owns.specs` in `docs/testing/qa-module-registry.json`;
   - add it to §7 Traceability of the module doc, on the row of each scenario ID it covers;
   - remove any §8 gap row the spec now closes.
8. **Verify:** `make qa-docs-check` must pass.

## Skeleton (Playwright, as an example)

```ts
import { test, expect } from '@playwright/test';

test.describe('<Feature>', () => {
  test('<MODULE>-FE-001 — <behaviour>', async ({ page, request }) => {
    // Arrange: deterministic data through the API or a seed helper
    // Act: drive the UI the way a user would
    await page.goto('/<route>');
    await page.getByRole('button', { name: '<Action>' }).click();
    const dialog = page.getByRole('dialog');
    await dialog.getByLabel('<Field>').fill('<unique value>');
    await dialog.getByRole('button', { name: 'Save' }).click();
    // Assert: the observable outcome, which survives a reload
    await expect(page.getByRole('row', { name: /<unique value>/ })).toBeVisible();
    await page.reload();
    await expect(page.getByRole('row', { name: /<unique value>/ })).toBeVisible();
  });
});
```
