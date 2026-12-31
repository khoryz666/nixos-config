"""Demo-video helpers on Playwright: captions, title cards, cursor, recorded clips, off-camera chores, ffmpeg join.

CLI: pw demokit.py frames VIDEO [EVERY_SECONDS] [OUT_PREFIX]   (3x3 contact sheets to review a video)
"""
import glob
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

SPEED = float(os.environ.get("DEMO_SPEED", "1"))  # 0.1 = dry run; every wait() scales by it
HIDE = os.environ.get("DEMO_HIDE", "")  # CSS selector(s) to hide on screen, e.g. dev-only widgets

# Caption bar (bottom; top on phones), title card, fake cursor and click outline. Re-created on every load.
OVERLAY_JS = r"""
(hide) => {
  if (window.__demo) return;
  window.__demo = true;
  const css = document.createElement('style');
  css.textContent = `
    #demo-cap{position:fixed;left:50%;bottom:28px;transform:translateX(-50%);z-index:2147483647;
      max-width:min(92vw,1100px);background:rgba(0,0,0,.88);color:#fff;border-radius:8px;
      padding:14px 24px;font:500 22px/1.4 system-ui,sans-serif;text-align:center;pointer-events:none;
      transition:opacity .25s}
    #demo-cap:empty{opacity:0}
    #demo-cap b{font-weight:700;color:#fff}
    #demo-card{position:fixed;inset:0;z-index:2147483646;display:none;align-items:center;justify-content:center;
      flex-direction:column;gap:16px;background:#000;color:#fff;
      font-family:system-ui,sans-serif;text-align:center;padding:24px}
    #demo-card h1{font-size:52px;margin:0;font-weight:700}
    #demo-card p{font-size:24px;margin:0;opacity:.85;max-width:900px}
    #demo-cursor{position:fixed;z-index:2147483647;width:22px;height:22px;margin:-11px 0 0 -11px;border-radius:50%;
      background:rgba(239,68,68,.45);border:2px solid #ef4444;pointer-events:none;transition:transform .15s;left:-50px;top:-50px}
    #demo-cursor.down{transform:scale(.6)}
    .demo-hl{outline:3px solid #ef4444 !important;outline-offset:3px !important;border-radius:6px}
    ${hide ? hide + '{display:none !important}' : ''}
    @media (max-width:600px){#demo-cap{font-size:15px;line-height:1.35;padding:10px 14px;bottom:auto;top:10px;width:92vw}
      #demo-card h1{font-size:32px}#demo-card p{font-size:18px}}`;
  const add = () => {
    document.head.appendChild(css);
    for (const id of ['demo-cap', 'demo-card', 'demo-cursor']) {
      const d = document.createElement('div'); d.id = id; document.body.appendChild(d);
    }
    const cur = document.getElementById('demo-cursor');
    addEventListener('mousemove', e => { cur.style.left = e.clientX + 'px'; cur.style.top = e.clientY + 'px'; }, true);
    addEventListener('mousedown', () => cur.classList.add('down'), true);
    addEventListener('mouseup', () => cur.classList.remove('down'), true);
    try {  // keep the caption across full page loads
      const s = JSON.parse(sessionStorage.getItem('demo-cap') || 'null');
      if (s) document.getElementById('demo-cap').innerHTML = s;
    } catch {}
  };
  if (document.body) add(); else addEventListener('DOMContentLoaded', add);
}
"""


# ---------------------------------------------------------------- on-screen helpers

def read_time(html, hold=0.0):
    """Seconds a caption stays: ~14 characters per second, at least 2.5 s."""
    return max(hold, 2.5, len(html) / 14)


def wait(page, seconds):
    page.wait_for_timeout(int(seconds * 1000 * SPEED))


def caption(page, html, hold=0.0):
    """Show a caption (HTML; <b> is highlighted) and wait long enough to read it."""
    page.evaluate(
        """h => { try { sessionStorage.setItem('demo-cap', JSON.stringify(h)); } catch {}
                  const c = document.getElementById('demo-cap'); if (c) c.innerHTML = h; }""", html)
    wait(page, read_time(html, hold))


def clear_caption(page):
    page.evaluate(
        """() => { try { sessionStorage.removeItem('demo-cap'); } catch {}
                  const c = document.getElementById('demo-cap'); if (c) c.innerHTML = ''; }"""
    )


def title_card(page, title, sub="", hold=3.5):
    clear_caption(page)
    page.evaluate(
        """([t, s]) => { const c = document.getElementById('demo-card');
             if (!c) return;
             c.textContent = '';
             const h = document.createElement('h1'); h.textContent = t;
             const p = document.createElement('p'); p.textContent = s;
             c.append(h, p); c.style.display = 'flex'; }""", [title, sub])
    wait(page, hold)
    page.evaluate("() => { const c = document.getElementById('demo-card'); if (c) c.style.display = 'none'; }")


def _point(page, loc):
    loc.scroll_into_view_if_needed()
    box = loc.bounding_box()
    if box:
        page.mouse.move(box["x"] + box["width"] / 2, box["y"] + box["height"] / 2, steps=12)


def _outline(loc, on):
    try:
        loc.evaluate(f"e => e.classList.{'add' if on else 'remove'}('demo-hl')")
    except Exception:  # element went away (e.g. the click closed it)
        pass


def show(page, loc, seconds=1.2):
    """Move the cursor to an element and outline it, without clicking."""
    loc = loc.first
    _point(page, loc)
    _outline(loc, True)
    wait(page, seconds)
    _outline(loc, False)


def click(page, loc, pause=0.7):
    """Visible click: wait, move the cursor, outline, click."""
    loc = loc.first
    loc.wait_for(state="visible")
    _point(page, loc)
    _outline(loc, True)
    wait(page, pause)
    _outline(loc, False)
    loc.click()
    wait(page, 0.5)


def type_in(page, loc, text, delay=60):
    """Type like a person. Select-all instead of clearing: an empty number field can fire validation toasts."""
    loc = loc.first
    _point(page, loc)
    loc.click()
    loc.press("Control+a")
    loc.press_sequentially(str(text), delay=int(delay * SPEED))
    wait(page, 0.3)


def scroll_to(page, loc, seconds=1.0):
    loc.first.evaluate("e => e.scrollIntoView({behavior: 'smooth', block: 'start'})")
    wait(page, seconds)


# ---------------------------------------------------------------- recording

def launch(p):
    """Same browser choice as the playwright-screenshot skill (bundled, else system Chrome)."""
    pw_scripts = Path(__file__).resolve().parents[2] / "playwright-screenshot" / "scripts"
    sys.path.insert(0, str(pw_scripts))
    try:
        from pwkit import _launch
        return _launch(p)
    except ImportError:
        return p.chromium.launch()


CANVAS = {"width": 1920, "height": 1080}  # every clip is fitted and centered on this, so desktop and phone mix
BACKDROP = "0x0f172a"


def _concat_file_line(path):
    resolved = str(Path(path).resolve())
    if "\n" in resolved or "\r" in resolved:
        raise ValueError(f"path contains newline: {resolved!r}")
    escaped = resolved.replace("'", r"'\''")
    return f"file '{escaped}'"


def frames_to_clip(shots, end_time, dst, canvas=CANVAS):
    """shots: [(jpeg_path, timestamp_s)] as the screencast sent them (only on change).
    Each frame lasts until the next one; the last until end_time. Output: mp4 fitted onto canvas."""
    if not shots:
        raise RuntimeError("no frames were captured")
    listing = Path(dst).with_suffix(".frames.txt")
    lines = []
    for (path, t), nxt in zip(shots, shots[1:] + [(None, end_time)]):
        lines += [_concat_file_line(path), f"duration {max(nxt[1] - t, 0.001):.3f}"]
    lines.append(_concat_file_line(shots[-1][0]))  # concat demuxer ignores the last duration otherwise
    listing.write_text("\n".join(lines) + "\n")
    w, h = canvas["width"], canvas["height"]
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(listing),
                    "-vf", f"scale={w}:{h}:force_original_aspect_ratio=decrease:flags=lanczos,"
                           f"pad={w}:{h}:(ow-iw)/2:(oh-ih)/2:color={BACKDROP},setsar=1,fps=25,format=yuv420p",
                    "-c:v", "libx264", "-crf", "18", "-preset", "medium", str(dst)], check=True)
    listing.unlink()
    return dst


class Screencast:
    """Chrome's own screencast: real device pixels (Playwright's recorder draws a 2x phone small in a corner)."""

    def __init__(self, page, folder, width, height):
        self.folder, self.shots = Path(folder), []
        self.folder.mkdir(parents=True, exist_ok=True)
        self.cdp = page.context.new_cdp_session(page)
        self.cdp.on("Page.screencastFrame", self._frame)
        self.cdp.send("Page.startScreencast", {"format": "jpeg", "quality": 92,
                                               "maxWidth": width, "maxHeight": height})

    def _frame(self, event):
        import base64
        if getattr(self, "stopped", False):  # a late frame after stop(): its folder is gone
            return
        path = self.folder / f"{len(self.shots):06d}.jpg"
        path.write_bytes(base64.b64decode(event["data"]))
        ts = event.get("metadata", {}).get("timestamp")
        self.shots.append((path, ts if ts is not None else time.time()))
        self.cdp.send("Page.screencastFrameAck", {"sessionId": event["sessionId"]})

    def stop(self, dst, canvas=CANVAS, save=True):
        end = time.time()
        self.stopped = True
        try:
            self.cdp.send("Page.stopScreencast")
        except Exception:
            pass
        try:
            if save:
                frames_to_clip(self.shots, end, dst, canvas)
        finally:
            shutil.rmtree(self.folder, ignore_errors=True)
        return dst


class Recorder:
    """Each clip() is one recorded browser context (one role, one scene); chore() runs off camera.

    size: CSS viewport, e.g. {"width": 1600, "height": 900}; scale=2 for a sharp phone.
    clip() can override size/scale per clip (e.g. a desktop clip, then phone clips).
    """

    def __init__(self, browser, out_dir, size, scale=1, start_url="about:blank", chore_size=None, canvas=CANVAS):
        self.browser, self.out, self.size, self.scale, self.canvas = browser, Path(out_dir), size, scale, canvas
        self.start_url, self.chore_size, self.n = start_url, chore_size or {"width": 1600, "height": 900}, 0
        self.out.mkdir(parents=True, exist_ok=True)
        for old in self.out.glob("[0-9][0-9]-*.mp4"):
            old.unlink()

    def context(self, size=None, scale=1):
        if size is None:  # chores run on a desktop screen whatever the video size
            kw = dict(viewport=self.chore_size)
        else:
            kw = dict(viewport=size, device_scale_factor=scale, is_mobile=scale > 1, has_touch=scale > 1)
        ctx = self.browser.new_context(**kw)
        ctx.add_init_script(f"({OVERLAY_JS})({json.dumps(HIDE)})")
        return ctx

    def _run(self, page, fn):
        try:
            fn(page)
        except Exception:
            page.screenshot(path=str(self.out / "error.png"))
            print("failed; see", self.out / "error.png", file=sys.stderr)
            raise

    def clip(self, name, fn, size=None, scale=None):
        """Record fn(page) as clip NN-name.mp4."""
        size, scale = size or self.size, scale or self.scale
        ctx = self.context(size, scale)
        page = ctx.new_page()
        page.goto(self.start_url)
        self.n += 1
        dst = self.out / f"{self.n:02d}-{name}.mp4"
        cast = Screencast(page, self.out / "frames", size["width"] * scale, size["height"] * scale)
        ok = False
        try:
            self._run(page, fn)
            ok = True
        finally:
            try:
                cast.stop(dst, self.canvas, save=ok)
            finally:
                ctx.close()
        print("clip", dst)

    def chore(self, fn):
        """Run fn(page) fast and unrecorded: setup steps the audience already knows."""
        global SPEED
        old, SPEED = SPEED, 0.02
        ctx = self.context()
        try:
            self._run(ctx.new_page(), fn)
        finally:
            ctx.close()
            SPEED = old


def join(out_dir, mp4):
    """Concatenate the clips (already on the same canvas) in order into one mp4."""
    out_dir = Path(out_dir).resolve()  # concat resolves list entries against the list's folder
    clips = sorted(glob.glob(os.path.join(glob.escape(str(out_dir)), "[0-9][0-9]-*.mp4")))
    if not clips:
        raise SystemExit(f"no clips in {out_dir}")
    listing = out_dir / "list.txt"
    listing.write_text("".join(_concat_file_line(c) + "\n" for c in clips))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(listing),
                    "-c", "copy", "-movflags", "+faststart", str(mp4)], check=True)
    print("video", mp4)
    return mp4


def frames(video, every=10, prefix=None):
    """3x3 contact sheets, one frame every `every` seconds. Look at them before handing the video over."""
    prefix = prefix or str(Path(video).with_suffix("")) + "-frames"
    ff_prefix = prefix.replace("%", "%%")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(video),
                    "-vf", f"fps=1/{every},scale=640:-1,tile=3x3", f"{ff_prefix}-%02d.png"], check=True)
    sheets = sorted(glob.glob(f"{glob.escape(prefix)}-*.png"))
    print("\n".join(sheets))
    return sheets


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "frames":
        frames(sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 10, sys.argv[4] if len(sys.argv) > 4 else None)
    else:
        sys.exit(__doc__)
