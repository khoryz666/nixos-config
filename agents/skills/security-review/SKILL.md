---
name: security-review
description: >-
  Security review of a diff, feature or repository: secrets, data exposure,
  unsafe file handling, auth, dependencies and LLM-specific risks. Use before
  releases, or when code touches parsing, storage, auth, networking, legal or
  client data.
---

# security-review

Review only. Edit nothing unless asked.

## Method

```
attacker input ──▶ entry point ──▶ trust boundary ──▶ sink
```

Trace that path in the actual code, not comments. Verify with a test or command
where possible. No finding without a path.

Start with `python3 <skill>/scripts/find_secrets.py` (tracked files, where
`<skill>` is this skill's directory) and `find_secrets.py history` (all added
lines, all branches). Output is redacted. A hit in history needs rotation, not
just deletion.

## Checklist

| Area | Look for |
|---|---|
| Secrets and PII | keys, tokens, `.env`, SSH keys, client names, document text in logs, fixtures, commits, errors |
| Data flow | network calls, telemetry, model providers, uploads, temp files, backups |
| Files | path traversal, symlinks, zip bombs, hostile PDF, DOCX, ODT or archives, temp permissions, TOCTOU |
| Auth and local API | token generation, bind address, CSRF, rate limits, privilege, session lifetime |
| Dependencies | lockfile, install scripts, abandoned packages, supply chain |
| LLM | prompt injection from documents, tool permissions, output run as code, model downloads, data sent out |
| Errors and logs | no secrets, no document text, no stack traces to users |
| Retention | index, cache, backups and deletion really remove data |

A local legal-document app also needs client-file confidentiality, index and
temp permissions, hostile PDF parsing, local API exposure, and proof no
document text leaves the machine.

## Output

Follows the `write` skill. Three sections, **Must fix**, **Should fix**,
**Notes**. Each finding is a table row of what, where, impact, fix and proving
check. Redact secrets. Never test third-party systems or real client data.
