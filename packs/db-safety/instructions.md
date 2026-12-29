## Database safety

- **Never run a destructive database command, and never override a data-loss refusal** — against
  *any* database, test and local ones included: no reset, drop, flush, truncate or downgrade, no
  `--accept-data-loss` / `--force-reset`. Stop and ask a human to run the command themselves.
- **A command that can destroy data depending on the target** (a dev-mode migrate, a schema push, a
  rollback, SQL that writes through a database client, running a `.sql` file) needs the human's
  confirmation every time. Say which database it points at before asking.
- A hook enforces both, but does not see programs that issue SQL themselves (`node -e`,
  `python -c`, ORM scripts); the rules still apply to them.
- A test database is synced only through `make test`, which must first verify that its target
  really is a test database.
- **Before any schema change or migration, read `docs/development/MIGRATION_SAFETY.md`:** expand →
  migrate → contract, each phase its own PR; never rename or edit an applied migration; every PR
  with a migration completes its checklist.
