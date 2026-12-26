# Migration Safety

> Managed by dev-kit (db-safety pack). Applies to every schema change in {{PROJECT_NAME}},
> whatever the migration tool. Project-specific notes belong in the project section of
> `CLAUDE.md`, not here (`kit update` replaces this file).

**Rule zero:** shared environments (staging, production, anything with data someone cares about)
only ever *apply* committed migrations with the tool's deploy/apply command. The
generate-and-apply "dev" mode (which may reset a database that has drifted) runs only against a
disposable local database.

---

## 1. Expand → migrate → contract

A breaking change (rename, type change, new `NOT NULL`, drop) is never one migration. It is three
phases, each in its own PR, each deployed and verified before the next.

| Phase | What ships | Safe to deploy because |
|---|---|---|
| **1. Expand** | New nullable column / new table / new index. No code depends on it yet. | Purely additive: old code ignores it. |
| **2. Migrate** | Backfill existing rows (narrow `WHERE`, idempotent); code writes both and reads the new one. | Old and new shapes both valid; can be reverted without data loss. |
| **3. Contract** | `NOT NULL` / unique / FK constraint; drop the old column — one release after phase 2. | Nothing reads the old shape any more; verified in a real environment. |

### Patterns

- **Rename** = add new column → copy data → switch reads/writes → drop old column later.
  Migration tools often generate a rename as `DROP` + `ADD`: the data is gone.
- **Type change** = add a column of the new type → cast/backfill → switch code → drop the old one.
- **New required column** = add nullable (or with a real business default) → backfill → set
  `NOT NULL` in a later migration.
- **Drop** = stop reading and writing the column first; keep it (nullable) for one release; drop
  it in a follow-up PR.
- **New constraint** (`UNIQUE`, `FOREIGN KEY`, `NOT NULL`, `CHECK`) on existing data = query for
  violating rows and fix them first; the constraint migration fails on the first bad row.

---

## 2. Dangerous patterns

| Pattern | Risk | Mitigation |
|---|---|---|
| `SET NOT NULL` with no preceding backfill | Migration fails on existing rows (crash-loop on deploy) | Backfill in phase 2, constrain in phase 3 |
| Sentinel default (`0`, `''`, `'N/A'`) | Breaks falsy guards (`value \|\| fallback`) and type checks; looks like real data | Use `NULL` or a real business default |
| Column rename | Generated as `DROP` + `ADD` — data lost | Expand-contract |
| `DROP COLUMN` / `DROP TABLE` | Immediate, irreversible data loss | Stop using it first; drop one release later |
| `ALTER COLUMN … TYPE` on a populated column | Silent truncation or cast failure | New typed column, migrate data, drop old |
| Unbounded data fix (`UPDATE t SET …` with no `WHERE`) | Rewrites rows it should not touch | Narrow `WHERE`; log row counts before/after |
| Hand-picked migration timestamp/sequence | Runs before the migration it depends on; fails only on a fresh database | Let the tool generate it, or use the current UTC time |
| Editing or renaming an applied migration | Tool sees a "new" migration and re-runs it; or checksums mismatch | Never touch an applied migration — add a new one |
| Raw SQL built by string concatenation in a backfill | SQL injection, quoting bugs | Parameterised queries only |

---

## 3. Never rename or edit an applied migration

Migration tools track migrations by name (and often checksum). Once a migration has been applied
**anywhere** — a teammate's laptop, CI, staging — its name and content are frozen:

- To change what it did, add a new migration.
- If it was only ever applied to your own disposable local database, ask a human to reset that
  database rather than renaming the migration.
- Repairing the tool's history table (marking a migration applied or rolled back) never undoes
  SQL. Confirm the real schema state before choosing which one.

---

## 4. Rollback

Prefer **roll-forward** (a corrective migration) once the new schema has accepted writes. Rolling
the application back to a build that predates a migration means old code meets the new schema:
only safe when the migration was purely additive. Before any rollback, list the migrations
between the last good release and the bad one; a non-empty list means forward-fix.

---

## 5. Destructive commands

Agents never run commands that drop, reset, flush or truncate a database, or override a tool's
data-loss refusal — against any database, test ones included. That means no `--accept-data-loss` /
`--force-reset`, no `migrate reset` / `db:drop` / `db:reset` / `flush` / `downgrade base`, no
`dropdb`, no SQL `DROP` / `TRUNCATE`, no `FLUSHALL`. A human runs such a command themselves when it
is truly intended.

Commands that can destroy data depending on the target (a dev-mode migrate, a schema push, a
migration rollback, SQL `UPDATE`/`DELETE`/`INSERT`/`ALTER` through a database client, running a
`.sql` file) need the human's confirmation every time, with the database they point at named first.

**Enforced** for Claude Code by the PreToolUse hook `.claude/hooks/db-safety-guard.mjs` and for
Copilot by `.github/hooks/db-safety/guard-tool.sh` (same rules). Project-specific commands go in
`.claude/db-safety.json` (`{"deny": [regex…], "ask": [regex…]}`). Programs that issue SQL themselves
(`node -e`, `python -c`, ORM scripts) are not seen by the hook; the rule still applies to them. Test
the gate with `make db-safety-test`.

---

## 6. Migration review checklist

Copy into every PR that adds a migration:

```markdown
### Migration review
- [ ] Additive only, or part of a documented expand-contract plan (phase: expand / migrate / contract)
- [ ] No `DROP COLUMN` / `DROP TABLE` without a contract-phase plan in the issue
- [ ] No `SET NOT NULL` without a backfill in this or an earlier, already-deployed migration
- [ ] No rename and no in-place type change on a populated column
- [ ] No sentinel defaults (`0`, `''`) — `NULL` or a real business value
- [ ] Every data-fix `UPDATE`/`DELETE` has a narrowing `WHERE` and is idempotent
- [ ] New constraints: existing data checked for violations first
- [ ] Generated SQL read by a human (not only the schema diff)
- [ ] Migration name/sequence generated by the tool (sorts after everything it depends on)
- [ ] No previously applied migration renamed or edited
- [ ] Applied cleanly with the deploy/apply command on a fresh database and on a copy of the current one
- [ ] Rollback or roll-forward plan stated
```
