---
name: playwright-screenshot
description: >-
  Drive a web app with Playwright (MCP or Python) on Linux: sign in, click
  through, inspect console/DOM, screenshot, prove a fix before/after. Use for
  "take screenshots", "check it in the browser", "playwright".
---

# playwright-screenshot

`<skill>` is this skill's directory. Pick the tool by job.

| Approach | Use for |
|---|---|
| Playwright MCP (`playwright` server) | Live exploration, accessibility snapshots, console and network checks, quick UI screenshots |
| `pwkit.py` (`<skill>/scripts/pw`) | Repeatable before/after fix proofs, env-var sign-ins, element crops and `playwright-video` |

MCP saves automatic shots to `/tmp/pw-shots`, matching `PW_OUT`. View every
screenshot before reporting.

## Scripted (`pwkit.py`)

`<skill>/scripts/pw` runs Python with Playwright. `pwkit` uses the bundled
browser, else system Chrome or Chromium.

Look first with `PW_USER=.. PW_PASS=.. <skill>/scripts/pw <skill>/scripts/pwkit.py URL`.

```python
import os, sys; sys.path.insert(0, "<skill>/scripts")
from pwkit import page, login, probe, shot
with page() as pg:
    login(pg, URL, os.environ["PW_USER"], os.environ["PW_PASS"])
    probe(pg)                               # stuck? probe here
    shot(pg.get_by_role("dialog"), "after") # page or one element
```

Shots go to `$PW_OUT` (default `/tmp/pw-shots`).

## Rules

- Local or throwaway environments. Ask before writing to shared data.
- Credentials come from the user or env vars. Never print, commit or hunt for
  them.
- Locate with `get_by_role(name=)`, `get_by_placeholder`, `get_by_label`, and
  `exact=True` when names overlap. Open tabs, filters or search hiding rows
  first.
- Wait on state (`wait_for_url`, `locator.wait_for()`, `networkidle`), never
  sleeps.
- A timeout usually means a confirm dialog, another tab or the wrong page.
- Print and assert the result text. A screenshot alone can show stale data.

## Before and after a fix

Same data, same script, a `before` or `after` argument. Swap only the code and
restore the fix last. Confirm the server reloaded. Supabase's edge runtime
caches functions, so restart its container, then `kong`. With Podman, set
`DOCKER_HOST=unix://$XDG_RUNTIME_DIR/podman/podman.sock`.
