## Hub — mockups, diagrams and reference pages (hub pack)

- {{PROJECT_NAME}} has **one hub**: the static site in `docs/hub/` (`make hub-serve`). Never start a
  second hub, a separate design document, a standalone diagram file or a new artifact — add a page
  to it. **Before any hub work, read `.claude/commands/hub.md`** (`/hub`): page formats, publishing
  and the checks `make hub-check` enforces.
- The repo copy is the source of truth: a hub change is committed on the issue's branch and reviewed
  in its PR, and published after the merge.
- **Only the owner picks a design option.** `/hub propose` publishes the options, `/hub decide`
  records the pick and deletes the losing ones. If the pick is unclear, ask.
- After merging a change that a design, diagram or reference page shows: `/hub ship`.
- **Never put secrets, keys, real user data or customer content in the hub**: more people may read a
  published hub than the repository.
