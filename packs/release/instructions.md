## Release management

- **Release only through `/release vX.Y.Z`** (`.claude/commands/release.md`). Before any release,
  hotfix or rollback work, read `docs/release/RELEASE_STRATEGY.md`: versioning, branches, notes, and
  what not to do.
- **Agents never push a tag or a release branch, publish a release, or deploy.** They print the
  command; a human runs it.
- **A PR that needs an operator step adds its row to `docs/release/RELEASE_OPS_LEDGER.md` in the same
  PR** (any `## Operator actions` that is not "None"). *Why:* steps reconstructed from memory at
  release time get missed.
- **Cut a hotfix from the production tag**, never from `{{DEFAULT_BRANCH}}`: it may hold unreleased work.
- **Never roll back past a migration** — old code meets a new schema. Forward-fix instead.
- **Never delete a release branch**: a deploy target may pin it.
