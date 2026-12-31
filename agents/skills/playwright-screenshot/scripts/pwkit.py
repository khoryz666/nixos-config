"""Playwright helpers. CLI: pw pwkit.py URL  (probe a page; signs in first if PW_USER/PW_PASS are set)."""
import os
import shutil
import sys
from contextlib import contextmanager
from pathlib import Path

from playwright.sync_api import sync_playwright

OUT = Path(os.environ.get("PW_OUT", "/tmp/pw-shots")).resolve()


def _launch(p):
    # Bundled browser first, then whatever Chrome/Chromium the system has
    try:
        return p.chromium.launch()
    except Exception as first:
        for channel in ("chrome", "msedge"):
            try:
                return p.chromium.launch(channel=channel)
            except Exception:
                pass
        for exe in ("chromium", "chromium-browser", "google-chrome"):
            exe_path = shutil.which(exe)
            if exe_path:
                try:
                    return p.chromium.launch(executable_path=exe_path)
                except Exception:
                    pass
        raise first


@contextmanager
def page(width=1440, height=900):
    with sync_playwright() as p:
        browser = _launch(p)
        try:
            yield browser.new_page(viewport={"width": width, "height": height})
        finally:
            browser.close()


def login(pg, url, user, password, user_label="Email", pass_label="Password", submit="Sign In"):
    pg.goto(url, wait_until="networkidle")
    pg.get_by_label(user_label).fill(user)
    pg.get_by_label(pass_label).fill(password)
    start = pg.url
    pg.get_by_role("button", name=submit).click()
    pg.wait_for_url(lambda u: u != start, timeout=30000)  # SPA that keeps its URL: pass a locator wait instead
    pg.wait_for_load_state("networkidle")


def shot(target, name):
    """Screenshot a page or one element (e.g. a dialog) to OUT/name.png; prints the absolute path."""
    if not name or Path(name).name != name or name in (".", ".."):
        raise ValueError(f"unsafe screenshot name: {name!r}")
    OUT.mkdir(parents=True, exist_ok=True)
    path = (OUT / f"{name}.png").resolve()
    if path.parent != OUT:
        raise ValueError(f"unsafe screenshot name: {name!r}")
    target.screenshot(path=str(path))
    print(path)
    return path


def probe(pg, name="probe"):
    """Print what can be clicked or filled, then screenshot. Use before writing locators."""
    try:  # SPAs render after networkidle
        pg.locator("button, a, input").first.wait_for(timeout=5000)
        pg.wait_for_timeout(500)
    except Exception:
        pass
    print("url:", pg.url)
    for role in ("link", "button", "tab", "dialog"):
        texts = [t.strip().replace("\n", " ")[:80] for t in pg.get_by_role(role).all_inner_texts() if t.strip()]
        if texts:
            print(f"{role}:", texts)
    for field in pg.locator("input, select, textarea").all():
        print("field:", field.evaluate(
            "e => [e.tagName, e.type, e.placeholder, e.name || e.id, e.labels?.[0]?.innerText].filter(Boolean).join(' | ')"))
    return shot(pg, name)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    with page() as pg:
        if os.environ.get("PW_USER"):
            pw_pass = os.environ.get("PW_PASS")
            if pw_pass is None:
                sys.exit("PW_USER is set without PW_PASS")
            login(pg, sys.argv[1], os.environ["PW_USER"], pw_pass)
        else:
            pg.goto(sys.argv[1], wait_until="networkidle")
        probe(pg)
