---
name: Incident
about: Production is broken or degraded — open this first, fill it in as you go
title: "Incident: "
labels: ["incident"]
---

<!-- Open it while it is happening: a timeline written afterwards from memory is wrong.
     Speed matters more than ceremony. Rollback rules: docs/release/RELEASE_STRATEGY.md §8.
     No secrets, no user data, no credentials in this issue. -->

## What is broken
<!-- What users see, since when, which environment, which release (tag). -->

## Status
- [ ] Investigating
- [ ] Mitigated (impact stopped) —
- [ ] Resolved (cause fixed) —

**Who is handling it:**

## Did the release include a migration?
<!-- `git diff --name-only <last-good-tag>..<bad-tag> -- <migrations dir>`
     Empty → redeploy the previous good release. Non-empty → do not roll back: fix forward. -->

## Timeline
<!-- One line per event, with the time: first sign, what was tried, what changed. -->
-

## Follow-up
- [ ] Review written from `docs/release/INCIDENT_REVIEW_TEMPLATE.md`
- [ ] Each change from the review has its own issue
- [ ] `docs/release/OBSERVABILITY_CHECKLIST.md` updated if this was not caught by it
