# Architecture decisions — {{PROJECT_NAME}}

An Architecture Decision Record (ADR) states one decision, why it was needed and what it costs, so
the reason outlives the conversation it was made in. The Solutions Architect writes one for every
architecture-significant choice: a new pattern, dependency or provider, a data-model change with
migration risk, a contract change.

## Writing one

1. Copy [TEMPLATE.md](TEMPLATE.md) to `ADR-NNN-<slug>.md`. NNN is the highest number below plus
   one, three digits; a number is never reused.
2. Fill it in and link the issue.
3. Add a row to the index in the same pull request.

An accepted ADR is not rewritten: add a dated "Amendment" section, or write a new ADR and mark the
old one "Superseded by ADR-MMM".

## Index

| ADR | Title | Status | Date |
|---|---|---|---|
