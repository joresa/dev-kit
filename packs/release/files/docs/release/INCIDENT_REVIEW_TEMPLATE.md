# Incident review — <short title>

> Copy this file to `docs/release/incidents/YYYY-MM-DD-<slug>.md`, or paste it into the incident
> issue. **Blameless:** it describes what the system and the process allowed, never who was at
> fault. People acted on what they knew at the time; the review asks why that was reasonable to
> them, because the next person will be in the same position.

**Incident issue:** #<N> · **Date:** YYYY-MM-DD · **Duration:** <detected → resolved> ·
**Release:** vX.Y.Z · **Review written by:** <role>

## Impact
<Who was affected, how, for how long. Numbers where there are any. No names of users.>

## Timeline
<Times in one timezone. What happened and what was known at each point, not what should have been.>

| Time | Event |
|---|---|
| | First sign (and who or what noticed it) |
| | Declared an incident |
| | Mitigated (what stopped the impact) |
| | Resolved (what fixed the cause) |

## How it was detected
<An alert, a health check, a user report? How long between the cause and the detection? Which row
of `OBSERVABILITY_CHECKLIST.md` should have caught it?>

## Why it happened
<The chain of conditions, each one a "because". Stop at things that can be changed, not at
"human error": if a step was easy to get wrong, that is the finding.>

## What went well
<What limited the impact: a gate, a test, a fast rollback, a clear runbook step.>

## What we are changing
<Each item is an issue with an owner. A lesson without an issue is not a change.>

| Change | Issue | Owner |
|---|---|---|
| | #<N> | |

## Rule for the instructions
<If the incident teaches a rule, add one line to "What not to do" in `CLAUDE.md`: the rule, then
why. State it so it makes sense to someone who never heard of this incident.>
