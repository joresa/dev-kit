## Summary
<!-- 1–2 sentences: what this PR does and why. -->

Closes #<!-- issue number — "Closes", so the issue is linked and closed on merge -->

## Changes
<!-- Bullet list: file or area — change — reason. -->
-

## Test evidence
<!-- What was run and the result, with the pass/fail count. Say so if shellcheck was not installed. -->
- `bash tests/run.sh` —

## Review
<!-- What reviewed the branch diff (`/code-review`, another tool, or a person) and what came of it:
     each finding, and whether it was fixed or why it was left. "No findings" is a valid answer. -->
-

## Checklist
- [ ] Linked to an issue; the branch is `<type>/<issue>-<slug>` and holds that issue only
- [ ] `bash tests/run.sh` passes locally
- [ ] A test for every `bin/kit` behaviour changed, and a `node:test` suite for every pack script added or changed
- [ ] `VERSION` and `CHANGELOG.md` updated if a project receives something different (otherwise n/a)
- [ ] Nothing private: no product names, people, emails, hostnames, domains, GitHub Project IDs, or issue and ADR numbers from another project
- [ ] Review run on the branch diff, result posted above, every finding fixed or answered
