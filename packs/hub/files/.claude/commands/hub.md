---
description: Keep every mockup, diagram and reference page for {{PROJECT_NAME}} in the one project hub (docs/hub/) and publish it. Usage: /hub design <area> | /hub propose <area> — <title> — <issue> | /hub decide <area> — <picked> — <reason> | /hub ship <area|diagram> — <title> — <PR> | /hub diagram <slug> — <title> — <category> | /hub page <tab> <slug> — <title> | /hub status | /hub publish
---

Run the hub workflow for {{PROJECT_NAME}}: $ARGUMENTS

## The rule: one hub

{{PROJECT_NAME}} has **one** hub: the static site in `docs/hub/`. Every mockup, design option,
diagram and reference page goes into it. Never start a second hub, a separate design document, a
standalone diagram file or a new artifact for this project — add a page to the hub instead.

- **The repo copy is the source of truth.** The published copies (GitHub Pages, a claude.ai
  artifact) are views of it. Every `/hub` change is a repo edit, committed on the issue's branch
  and reviewed in its PR like code; `/hub publish` runs after the merge. Never commit to
  `{{DEFAULT_BRANCH}}`, and never edit a published copy directly.
- **Where it is published:** `HUB_TARGET` in `.kit/kit.json` — this project: `{{HUB_TARGET}}`
  (`pages` = GitHub Pages via `.github/workflows/hub-pages.yml`; `artifact` = one private claude.ai
  artifact; `both`; `none` = repo only).
- Never put secrets, keys, real user data or customer content in the hub — clearly fictional
  sample data only. A published hub may be read by more people than the repository.

| | |
|---|---|
| Home | `docs/hub/index.html` — tabs `#product` (default), `#designs`, `#system-design`, `#workflows`, `#qa`, `#cicd`, `#security`, `#env`, `#integrations` |
| Designs | `designs/guide.html` (design guide, pinned) · `designs/<area>.html` |
| System design | `diagrams/<slug>.html` |
| Reference tabs | `product/`, `workflows/`, `qa/`, `cicd/`, `security/`, `env/`, `integrations/` — `<folder>/<slug>.html`, each tab opening with `overview.html` |
| Shared (kit-owned) | `assets/hub.css`, `assets/hub.js`, `assets/diagram.js` + `assets/diagram.css` (diagram kit), `templates/design.html`, `templates/diagram.html`, `templates/page.html` |
| Checks | `make hub-check` (pre-commit hook when `docs/hub/` changes) · `make hub-status` · `make hub-serve` to preview |

`<area>` is a short kebab-case id for a part of the app (`auth`, `settings`, `onboarding`, …). If
the project keeps a module list (e.g. the testing pack's registry), use the same ids.

## Page kinds

**Design page** (`designs/<area>.html`, from `templates/design.html`) — one per app area, created
the first time something in that area is designed; never pre-created empty, never two per area.
Read `designs/guide.html` before proposing and meet its mockup checklist. Four parts, in order,
each between `<!-- HUB:<PART>:START -->` / `END`:

| Part | Holds | Mockups? |
|---|---|---|
| `IMPLEMENTED` | What is live, matching what was actually built, with issue + PR | yes |
| `ACCEPTED` | Owner-approved, not built yet, with its issue | yes |
| `PROPOSED` | Options waiting for the owner (Option A / B / C) | yes, while deciding |
| `DECISIONS` | One text line per decision, newest first | **no — text only** |

Each entry is `<article class="entry" id="e-<issue>-<slug>">` with an `h3` title, a `.meta` row
(status pill · `#issue` · `PR #N` or `PR —` · date) and the mockup inside `.mock` — the exact
format is in the comment at the top of `templates/design.html`. Mockups are inline HTML/CSS/SVG or
`data:` images: nothing loads from the network (remote images, fonts and scripts fail offline and
in published copies). `HUB:RELATED` links the area's diagrams (`../diagrams/<slug>.html`).

**Diagram page** (`diagrams/<slug>.html`, from `templates/diagram.html`) — one idea per page; split
rather than cram (~15 nodes). Categories, in index order: **Platform**, **Data**, **Product
flows**, **User journeys**. Three parts: `CURRENT` (as it works on `{{DEFAULT_BRANCH}}`) ·
`PLANNED` (approved, not built, linked to its issue or decision record) · `CHANGELOG`. Drawn
**only** with the diagram kit: a JSON spec in `<figure class="diagram"><script
type="application/json" class="diagram-spec">…</script></figure>`, format documented at the top of
`assets/diagram.js` (manual coordinates, or `"layout": "flow"`/`"grid"` with lanes and fitted
groups). Never screenshots, exports or another diagram tool; never restyle the kit per page.

**Reference page** (`<tab>/<slug>.html`, from `templates/page.html`) — Product, Workflows, QA,
CI/CD, Security, Environment, Integrations. Explains something that lives in the repo; the repo
wins when they disagree. `HUB:SOURCE` lists the files it describes; `HUB:CHANGELOG` its changes.
Environment pages list variable **names** and non-secret defaults only. The roadmap page (if any)
is built from GitHub milestones (`gh api repos/{{GITHUB_REPO}}/milestones`), dated, never by hand.

**Verified stamp** (diagram and reference pages): `<!-- HUB:VERIFIED -->Verified against <branch>
@ <sha7> · <YYYY-MM-DD><!-- /HUB:VERIFIED -->` — verify against code and config, not docs alone
(`git rev-parse --short HEAD`). Anything unconfirmable is said in the text, never drawn as fact. A
stamp older than 60 days is re-checked before anyone relies on the page. A new seed page reads
`Not verified yet` until someone checks it.

**Index** (`index.html`) — each tab shows only its own kind of page: a pinned entry page, one table
between `HUB:<TAB>:START`/`END` (`PRODUCT`, `DESIGNS`, `DIAGRAMS`, `WORKFLOWS`, `QA`, `CICD`,
`SECURITY`, `ENV`, `INTEGRATIONS`) and "How this tab works". One row per page:
`<tr id="<folder>-<slug>">` whose first cell links `<folder>/<slug>.html` (the design guide is
pinned and has no row). Designs rows: Area · Implemented · Accepted · Proposed · Updated (counts);
Diagrams rows: Diagram · Category · Verified (`date · sha7`) · Related designs; other tabs: Page ·
What it covers · Verified. `HUB:WAITING` has one `<li>` per area with proposals. Delete a table's
`empty-row` when its first real row arrives. When a reference tab's `overview.html` is created,
turn the pinned panel's heading into a link to it.

## Before every change

1. Work on the issue's branch, in its worktree. Read every file you will change (always
   `index.html` + the page) — never edit from memory.
2. Make the change; update the page's `HUB:UPDATED` (design pages) or stamp, its `index.html` row
   (counts, dates) and `HUB:UPDATED` in `index.html` — in the same commit.
3. `make hub-check` must pass (warnings are fine to commit; read them). Preview with
   `make hub-serve` when the change is visual.
4. Commit on the branch; the PR carries the hub change. Report the files you changed and the
   page link (`docs/hub/<folder>/<slug>.html#<part>`).

## Subcommands

### `/hub design <area>`
Create `designs/<area>.html` from `templates/design.html` (area name and id filled in) and its
`HUB:DESIGNS` row (sorted by name, counts 0/0/0). Refuse if the page exists — one page per area.

### `/hub propose <area> — <title> — <issue>`
1. `gh issue view <issue> --repo {{GITHUB_REPO}} --comments` — the problem, who it is for, the spec.
2. Read `designs/guide.html`, the area page (create it with `/hub design` if missing) and its
   Implemented entries — proposals build on what exists.
3. Add the option(s) under **Proposed**: full lifecycle → 2–3 options sharing a title prefix
   (`Option A · …`, `Option B · …`), each with its one-line trade-off; fast-track layout tweak → one
   mockup. Every option meets the guide's mockup checklist (every state, narrow and wide, dark
   mode if the product has it, accessibility notes, sample data only).
4. Update the row's Proposed count and add/refresh the area's `HUB:WAITING` line.
5. Comment on the issue with the options, the trade-offs, a recommendation, and the page path —
   asking the owner to pick. The card stays in `Design` until they do.

### `/hub decide <area> — <picked option> — <reason>`
Only on the owner's explicit pick — never on their behalf, never from a guess. If the owner has
not clearly picked one option, stop and ask.
1. Move the picked entry from **Proposed** to **Accepted** (pill `accepted`, same id, keep issue + date).
2. **Delete** every other option for that question — markup and images removed, not hidden,
   collapsed or kept "for reference". The log is the reference: a stale alternative left on the page
   gets built by mistake.
3. Add one line at the top of the **Decision log**: `<li><strong>YYYY-MM-DD</strong> · <question>
   · picked <a href="#e-…">…</a> · dropped: <names> — <reason> (#issue) · decided by the owner</li>`.
4. Update counts; remove the `HUB:WAITING` line when nothing is left under Proposed.
5. Comment the decision on the issue (the accepted mockup is now part of its spec), then the
   lifecycle moves on: `Arch Review` (full lifecycle) or `QA Scenarios` (fast-track).

### `/hub ship <area|diagram-slug> — <title> — <PR>`
After the PR merges (`/ship-issue` runs this when the issue had a hub entry or changed what a
diagram shows). `gh pr view <PR> --repo {{GITHUB_REPO}}` — confirm it merged, note what was built.
- **Design:** move the entry Accepted → Implemented with `PR #<PR>`; update the mockup to what was
  actually built (log material deviations); delete an Implemented entry it supersedes, with a log line.
- **Diagrams:** for every diagram whose subject the PR changed, update the spec, the stamp and a
  Change log line; move a matching Planned entry into Current.
- **Guide:** a new token or component → update `designs/guide.html`.
- **Reference pages:** a changed command, agent, hook, rule, test rule, CI/deploy config, security
  control, env var or provider → update the matching page, its stamp and Change log.
- Update index rows and dates. This is a follow-up change on a new branch with its own PR (never
  a push to a merged branch), then `/hub publish` after it merges.

### `/hub diagram <slug> — <title> — <category>`
Refuse if a diagram already covers that idea — update it instead. Otherwise create
`diagrams/<slug>.html` from `templates/diagram.html`; read the **code and config** it describes and
list them in the intro; draw it with the kit; check it renders (`make hub-serve`, no console
errors); stamp it; set `HUB:RELATED` both ways (and the design page's `HUB:RELATED`); add its
`HUB:DIAGRAMS` row in its category group.

### `/hub page <tab> <slug> — <title>`
`<tab>` is one of `product`, `workflows`, `qa`, `cicd`, `security`, `env`, `integrations`. Create
`<tab>/<slug>.html` from `templates/page.html`, name its sources in `HUB:SOURCE`, write it from
those sources, stamp it, add its `HUB:<TAB>` row. Refuse if a page already covers it.

### `/hub status`
Report without changing anything: `make hub-status` (open proposals waiting for the owner,
per-area counts, stamps older than 60 days or never verified, plus any errors such as pages
without rows), then for each **Accepted** entry whose issue is closed
(`gh issue view <N> --repo {{GITHUB_REPO}} --json state`) suggest `/hub ship`. With an artifact
target, also say whether the published version is behind `{{DEFAULT_BRANCH}}` (last publish date
vs. the last commit touching `docs/hub/`).

### `/hub publish`
Run on `{{DEFAULT_BRANCH}}` after the hub change merged, per `HUB_TARGET` (read it from
`.kit/kit.json` `.vars.HUB_TARGET`; it was `{{HUB_TARGET}}` at install). `make hub-check` first.

- **`pages`** — `.github/workflows/hub-pages.yml` deploys `docs/hub/` on every push to
  `{{DEFAULT_BRANCH}}` that touches it, so publishing is automatic. Verify:
  `gh run list --repo {{GITHUB_REPO}} --workflow hub-pages.yml --limit 3` (latest run green for
  the merge commit), then print the URL: `gh api repos/{{GITHUB_REPO}}/pages --jq .html_url`.
  First time (that call returns 404): Pages is not enabled. Tell the owner to set Settings → Pages
  → Source **GitHub Actions**, or — **after asking** — run
  `gh api -X POST repos/{{GITHUB_REPO}}/pages -f build_type=workflow`, then
  `gh workflow run hub-pages.yml --repo {{GITHUB_REPO}}`. Private repositories need a paid plan
  for Pages, and a Pages site can be public even when the repo is not — say so before enabling.
- **`artifact`** — with the claude-artifacts tools. The hub is **one** private artifact titled
  `{{PROJECT_NAME}} Hub`; its slug is `.vars.HUB_ARTIFACT_SLUG` in `.kit/kit.json`.
  - Slug empty (first publish): create it once with `publish_files` (no slug), title
    `{{PROJECT_NAME}} Hub`, one entry per file under `docs/hub/` with `as` = its path relative to
    `docs/hub/` (`index.html`, `assets/hub.css`, `designs/guide.html`, …). Write the returned slug
    into `.kit/kit.json` (`jq '.vars.HUB_ARTIFACT_SLUG = "<slug>"'`) and commit that on a branch
    with its own PR — never create a second artifact because the slug was not saved.
  - Slug set: `get_artifact` (note the live `version`) and `list_files`; then `publish_files` with
    `slug`, `base_version` = that version, and **only the files that changed** since the last
    publish (patch mode — the default). Files deleted from `docs/hub/` go in `remove`. Never
    `mode: "replace"`. On a version conflict, re-read (`get_artifact`), redo the publish from the
    current repo files and retry — never retry with a stale `base_version`.
  - Artifacts start private. Sharing is the owner's decision, done by them on claude.ai — never
    change who can see it, and never create a separate artifact to share one page (sharing the hub
    shares every page in it; if the owner needs one page shared on its own, ask first).
- **`both`** — `pages`, then `artifact`.
- **`none`** — nothing to publish; the hub is read in the repo (`make hub-serve`).

Report what was published, where (URL or artifact link) and the commit it came from.

## Rules

- One hub per project; one design page per area (four parts, mockups only in the first three);
  one diagram page per idea (kit only); one row per page in `index.html`.
- Losing options are deleted when the owner decides — one Decision log line keeps the reasoning.
- Never decide for the owner. Never pre-create empty pages. Never duplicate an area or a diagram.
- Every change goes through a branch and a PR; publish only from `{{DEFAULT_BRANCH}}`.
- Nothing loads from the network; relative links only (the hub opens from `file://`, a Pages
  sub-path and an artifact alike).
- WCAG 2.1 AA for the hub itself and every mockup in it (see `designs/guide.html` §5 and
  `.claude/rules/accessibility.md`).
- `make hub-check` (pre-commit hook) enforces the markers, stamps, index rows, diagram specs, links
  and the no-network rule.
- Never put secrets, keys, real user data or customer content in the hub.
