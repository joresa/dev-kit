---
description: Security review of the current branch diff (or a named file/feature) against common vulnerability classes and the project's own CLAUDE.md rules. Usage: /security-review [file or feature]
---

Run a security review for {{PROJECT_NAME}} on: $ARGUMENTS (default: the current branch diff)

## Instructions

1. **Scope:**
   ```bash
   git fetch origin --quiet
   git diff origin/{{DEFAULT_BRANCH}}...HEAD --stat
   git diff origin/{{DEFAULT_BRANCH}}...HEAD
   ```
   If `$ARGUMENTS` names a file or feature, focus there (and read its callers).
2. **Load the rules:** read `CLAUDE.md` — data-scoping, auth, secrets and "what not to do" rules of
   the project, and the files it names for the kind of change in the diff, are part of this review; a violation of one is at least HIGH.
3. **Run every check below** against the scope. Trace untrusted input from where it enters to where
   it is used.
4. **Report** with the format below. Do not fix unless asked.

---

## CRITICAL — must fix before merge
1. **Authorisation & data isolation** — every new entry point authenticates the caller; every read
   and write of user-owned data is scoped to that caller; ownership is checked before update/delete;
   no id-only lookups where scoping is required; no privilege escalation via mass-assignment of
   role/owner fields.
2. **Injection** — no string-built SQL/NoSQL/shell/template/LDAP/path expressions from input;
   parameterised queries only; file paths normalised and confined.
3. **Secrets** — no credentials, tokens or keys in tracked files, fixtures, logs, errors or
   client-side config (anything shipped to a browser or app is public).
4. **Sensitive data exposure** — responses and logs never carry passwords, raw tokens, full payment
   or identity numbers, or more personal data than the client needs.
5. **Destructive operations** — no code path or automation that can drop, truncate or reset real
   data; data-loss prompts are never auto-accepted; migrations are additive first.

## HIGH — should fix before merge
6. **Input validation** at every boundary (API, CLI, webhooks, file import, queue messages) —
   type, length, format, allowed values; uploads limited in size and type.
7. **Output encoding / XSS** — no unescaped user content rendered as HTML; no raw-HTML escape
   hatches without sanitising.
8. **Authentication & sessions** — tokens expire and can be revoked; secure cookie flags; password
   hashing with a slow algorithm; no user enumeration in error messages; rate limits on login,
   signup, reset and any expensive endpoint.
9. **SSRF / outbound calls** — user-controlled URLs are allow-listed; timeouts set.
10. **Cross-origin & headers** — no wildcard origins with credentials; security headers not disabled.
11. **Cryptography** — standard libraries only; no home-made crypto; low-entropy identifiers
    (emails, phone numbers, codes) are never stored as unkeyed hashes.
12. **Dependencies** — new packages are maintained, licence-compatible and free of known
    vulnerabilities (run the project's audit command if it has one); lockfile committed.

## MEDIUM — consider
13. Error messages leaking stack traces, internal paths or versions.
14. Missing audit trail for security-relevant actions (role changes, deletes, exports).
15. Overly broad permissions in CI tokens, cloud roles or agent settings.

---

## Output format

```markdown
## 🔒 Security Review — <scope>

### 🔴 CRITICAL
| # | Check | File:Line | Issue | Fix |
|---|---|---|---|---|

### 🟠 HIGH
| # | Check | File:Line | Issue | Fix |
|---|---|---|---|---|

### 🟡 MEDIUM
| # | Check | File:Line | Issue | Fix |
|---|---|---|---|---|

### ✅ Passed
- <check — what was verified>

### Verdict
Safe to merge / Needs fixes before merge / Blocked — critical issues found
```

## Rules
- Findings carry a file and line and a concrete fix; say how confident you are when it is a hypothesis.
- Never run destructive commands or attack live systems to prove a finding.
- Do not paste secret values into the report — name the file and line.
- A finding that needs an architectural change → escalate to the solutions architect.
- A real vulnerability in released code → open a `security`-labelled issue (private advisory if the
  repository is public) instead of describing the exploit in a public comment.
