# {{PROJECT_NAME}} — Observability checklist

> Can we tell that production is broken, why, and who acts? This file belongs to the project:
> fill in the "Here" column once, keep it true. `/pre-release-audit` reads it (dimension 11): an
> empty or "TODO" row is a warning, and a release that changes a row must update it.
> Name the project's own tools in the "Here" column; the questions stay the same for any tool.

| # | Question | Here (what, where to look) | Owner |
|---|---|---|---|
| 1 | **Structured logs.** Does the app write logs as structured records (level, time, request or job id, no secrets, no personal data), and where are production logs read? | TODO | TODO |
| 2 | **Error tracking.** Is an unhandled error in production recorded with its stack trace and release version, and does someone get told? | TODO | TODO |
| 3 | **Health endpoint.** Which URL or command says "this deploy is serving", and what does it check beyond "the process is up" (database, queue)? | TODO | TODO |
| 4 | **Alert owner.** When the health check fails or errors spike, who is alerted, by what route, and who is next when they do not answer? | TODO | TODO |

## After an incident

Open an issue with the **Incident** template while it is happening, and write the review from
[INCIDENT_REVIEW_TEMPLATE.md](INCIDENT_REVIEW_TEMPLATE.md) within a few days. If the incident was
found by a user and not by a row above, that row is the first follow-up.
