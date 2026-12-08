---
name: playwright-screenshot
description: >-
  Drive a web app with Playwright (Python) on Linux: sign in, click through,
  screenshot, prove a fix before/after. Use for "take screenshots", "check it in
  the browser", "playwright".
---

# playwright-screenshot

`<skill>/scripts/pw` runs Python that has Playwright (system or pipx). `pwkit`
uses the bundled browser, else system Chrome/Chromium.

Look first: `PW_USER=.. PW_PASS=.. <skill>/scripts/pw <skill>/scripts/pwkit.py URL`

Then script it:

```python
import os, sys; sys.path.insert(0, "<skill>/scripts")
from pwkit import page, login, probe, shot
with page() as pg:
    login(pg, URL, os.environ["PW_USER"], os.environ["PW_PASS"])
    probe(pg)                               # stuck? probe at that step
    shot(pg.get_by_role("dialog"), "after") # page or one element
```

Shots go to `$PW_OUT` (default `/tmp/pw-shots`). View them before reporting.

## Rules
- Use a local or throwaway environment. Ask before writing to shared data.
- Credentials come from the user or env vars. Never print, commit or hunt for them.
- Locators: `get_by_role(name=)`, `get_by_placeholder`, `get_by_label`;
  `exact=True` when names overlap. Rows hidden behind tabs, filters or search: open those first.
- Wait on state (`wait_for_url`, `locator.wait_for()`, `networkidle`), not sleeps.
- A timeout usually means a confirm dialog, another tab, or the wrong page.
- Print the result text and assert it; a screenshot alone can show stale data.

## Before/after a fix
Same data, same script, a `before`/`after` argument; swap only the code, and
restore the fix last. Confirm the server reloaded: Supabase's edge runtime
caches functions (restart its container, then `kong`, which 502s on the old
address). Podman instead of Docker: `DOCKER_HOST=unix://$XDG_RUNTIME_DIR/podman/podman.sock`.
