#!/usr/bin/env python3
"""Record a captioned video of an Android app from a story file.

Usage: droidkit.py STORY.py [--fast] [--out DIR]
STORY.py defines run(rec), see example_story.py. --fast waits a tenth as long, for a
dry run. Output: DIR/<story>/NN-*.mp4 and DIR/<story>.mp4 (DIR is /tmp/android-video).
Review it with: demokit.py frames VIDEO [EVERY_SECONDS]
"""

from __future__ import annotations

import argparse
import html
import importlib.util
import os
import re
import shlex
import subprocess
import sys
import time
from pathlib import Path

SKILLS = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(SKILLS / "android-screenshot" / "scripts"), str(SKILLS / "playwright-video" / "scripts")]
import demokit  # noqa: E402  the canvas, reading time and joining are the same as for web videos
import droid  # noqa: E402

SPEED = 1.0
W, H = demokit.CANVAS["width"], demokit.CANVAS["height"]
MARGIN = 40
REMOTE = f"/sdcard/android-video-{os.getpid()}.mp4"
LIMIT = 175  # screenrecord itself stops at 180 s


def wait(seconds: float) -> None:
    time.sleep(seconds * SPEED)


# ------------------------------------------------------------------ on the phone

class Scene:
    """What a story does on the phone. Captions and taps are noted, and drawn on the clip afterwards."""

    def __init__(self) -> None:
        self.began = time.monotonic()
        self.captions: list[list] = []  # [start, end, text]
        self.taps: list[tuple[float, int, int, float]] = []

    def now(self) -> float:
        return time.monotonic() - self.began

    def clear_caption(self) -> None:
        if self.captions and self.captions[-1][1] is None:
            self.captions[-1][1] = self.now()

    def caption(self, text: str, hold: float = 0) -> None:
        """Show a caption (<b> for the name of a button) until the next one, and wait long enough to read it."""
        self.clear_caption()
        self.captions.append([self.now(), None, text])
        wait(demokit.read_time(text, hold))

    def find(self, text: str, seconds: float = 20) -> tuple[int, int]:
        """The centre of the one thing on screen with exactly this text. Waits for it to appear."""
        end = time.monotonic() + seconds
        while True:
            try:
                places = {(x, y) for x, y, name, _ in droid.screen() if name == text}
            except SystemExit:
                places = set()
                if time.monotonic() > end:
                    raise
            if len(places) == 1:
                return places.pop()
            if time.monotonic() > end:
                raise RuntimeError(f"{len(places)} things on screen are called {text!r}")
            time.sleep(0.5)

    wait_for = find

    def tap(self, target: str | tuple[int, int], pause: float = 0.8) -> None:
        """Tap a text, or a place (x, y) when it has none."""
        x, y = self.find(target) if isinstance(target, str) else target
        self.taps.append((self.now(), x, y, pause))
        wait(pause)  # the viewer sees where, then what happens
        droid.adb("shell", "input", "tap", str(x), str(y))
        wait(0.8)

    def type_in(self, text: str) -> None:
        """Type into the field that has the focus."""
        if not text.isascii() or not text.isprintable():
            raise ValueError("`adb shell input text` knows only plain ASCII")
        for word in re.findall(r"\S+\s*", text):  # word by word, so it looks typed
            droid.adb("shell", "input text " + shlex.quote(word.replace(" ", "%s")))
        wait(0.5)

    def scroll(self, share: float = 0.5) -> None:
        """Scroll down by this share of the screen, or up when it is negative."""
        w, h = size()
        half = int(h * share / 2)
        droid.adb("shell", "input", "swipe", *map(str, (w // 2, h // 2 + half, w // 2, h // 2 - half, 600)))
        wait(0.8)

    def back(self) -> None:
        droid.adb("shell", "input", "keyevent", "BACK")
        wait(0.8)

    wait = staticmethod(wait)


def size() -> tuple[int, int]:
    """Width and height of the screen as it is held now."""
    found = re.findall(r"cur=(\d+)x(\d+)", droid.adb("shell", "dumpsys", "window", "displays").decode("utf-8", "replace"))
    if not found:
        sys.exit("could not read the size of the screen")
    return int(found[0][0]), int(found[0][1])


# ---------------------------------------------------------------------- drawing

def stamp(seconds: float) -> str:
    cs = round(max(seconds, 0) * 100)
    return f"{cs // 360000}:{cs // 6000 % 60:02}:{cs // 100 % 60:02}.{cs % 100:02}"


def words(text: str) -> str:
    """Caption text for ASS, where braces and backslashes are commands."""
    text = html.unescape(re.sub(r"</?b>", lambda m: "\x01" if m[0] == "<b>" else "\x02", text))
    text = text.replace("\\", "\\\u2060").replace("{", "\\{").replace("}", "\\}").replace("\n", "\\N")
    return text.replace("\x01", "{\\b1}").replace("\x02", "{\\b0}")


def place(w: int, h: int) -> tuple[int, int, int, int]:
    """(x, y, width, height) of the phone on the canvas: upright at the right, on its side at the top."""
    fit = min((W - 2 * MARGIN) / w, (H - 2 * MARGIN if h > w else H - 220) / h)
    pw, ph = round(w * fit / 2) * 2, round(h * fit / 2) * 2
    return (W * 2 // 3 - pw // 2 if h > w else (W - pw) // 2), MARGIN, pw, ph


def subtitles(scene: Scene, screen: tuple[int, int], length: float) -> str:
    x, y, w, h = place(*screen)
    upright = screen[1] > screen[0]
    # Beside an upright phone, under one on its side. Never on top of the app.
    layout = f"4,{MARGIN * 3},{W - x + MARGIN * 2},0" if upright else f"2,{MARGIN * 3},{MARGIN * 3},{MARGIN}"
    lines = [head(f"Style: Caption,sans-serif,44,&H00FFFFFF,&H00000000,&H00000000,0,1,0,0,{layout},1")]
    for start, end, text in scene.captions:
        lines.append(f"Dialogue: 0,{stamp(start)},{stamp(end if end is not None else length)},Caption,,0,0,0,,{words(text)}")
    r, k = 26, 14  # a circle from four curves, k past the middle of each side
    ring = (f"m {r} 0 b {r + k} 0 {2 * r} {r - k} {2 * r} {r} b {2 * r} {r + k} {r + k} {2 * r} {r} {2 * r} "
            f"b {r - k} {2 * r} 0 {r + k} 0 {r} b 0 {r - k} {r - k} 0 {r} 0")
    for tap in scene.taps:
        start, tx, ty = tap[0], tap[1], tap[2]
        pause = tap[3] if len(tap) > 3 else 0.8
        cx, cy = x + tx * w / screen[0], y + ty * h / screen[1]
        lines.append(f"Dialogue: 1,{stamp(start)},{stamp(start + pause * SPEED + 0.3)},Caption,,0,0,0,,"
                     f"{{\\an5\\pos({cx:.0f},{cy:.0f})\\1c&H4444EF&\\1a&H70&\\3c&H4444EF&\\bord3\\p1}}{ring}")
    return "\n".join(lines) + "\n"


def head(*styles: str) -> str:
    return "\n".join(("[Script Info]", "ScriptType: v4.00+", f"PlayResX: {W}", f"PlayResY: {H}", "", "[V4+ Styles]",
                      "Format: Name, Fontname, Fontsize, PrimaryColour, OutlineColour, BackColour, Bold, BorderStyle, "
                      "Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding", *styles, "", "[Events]",
                      "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text"))


def ffmpeg(folder: Path, *args: str) -> None:
    """Runs in folder, so that the ass filter gets a plain file name. The coding must match demokit's clips."""
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args, "-an", "-c:v", "libx264", "-crf", "18",
                    "-preset", "medium"] + ["out.mp4"], cwd=folder, check=True)


def draw(raw: Path, scene: Scene, screen: tuple[int, int], length: float, dst: Path) -> None:
    x, y, w, h = place(*screen)
    folder = raw.parent
    (folder / "clip.ass").write_text(subtitles(scene, screen, length), encoding="utf-8")
    # The phone sends a picture only when something changes, so the last one is held to the end.
    ffmpeg(folder, "-i", raw.name, "-t", f"{length:.2f}", "-vf",
           f"setpts=PTS-STARTPTS,fps=25,tpad=stop=-1:stop_mode=clone,scale={w}:{h}:flags=lanczos,"
           f"pad={W}:{H}:{x}:{y}:color={demokit.BACKDROP},setsar=1,ass=clip.ass,format=yuv420p")
    (folder / "out.mp4").replace(dst)


# -------------------------------------------------------------------- recording

class Recorder:
    def __init__(self, out: Path) -> None:
        self.out, self.n = out, 0
        self.work = out / "work"
        self.work.mkdir(parents=True, exist_ok=True)
        for old in out.glob("[0-9][0-9]-*.mp4"):
            old.unlink()

    def next(self, name: str) -> Path:
        if not name or Path(name).name != name or name in (".", ".."):
            raise ValueError(f"unsafe clip name: {name!r}")
        self.n += 1
        return self.out / f"{self.n:02d}-{name}.mp4"

    def card(self, title: str, sub: str = "", hold: float = 3.5) -> None:
        """A black card with white words, between clips."""
        length = max(hold * SPEED, 0.2)
        (self.work / "card.ass").write_text("\n".join((
            head("Style: Card,sans-serif,40,&H00FFFFFF,&H00000000,&H00000000,0,1,0,0,5,160,160,0,1"),
            f"Dialogue: 0,0:00:00.00,{stamp(length + 1)},Card,,0,0,0,,{{\\fs84\\b1}}{words(title)}{{\\r}}\\N\\N{words(sub)}\n")),
            encoding="utf-8")
        ffmpeg(self.work, "-f", "lavfi", "-i", f"color=c=black:s={W}x{H}:r=25", "-t", f"{length:.2f}",
               "-vf", "setsar=1,ass=card.ass,format=yuv420p")
        dst = self.next("card")
        (self.work / "out.mp4").replace(dst)
        print("card", dst)

    def clip(self, name: str, fn) -> None:
        """Record fn(scene), at most about three minutes."""
        dst, raw = self.next(name), self.work / "raw.mp4"
        screen = size()
        droid.adb("shell", "rm", "-f", REMOTE)
        process = subprocess.Popen(["adb", "shell", "screenrecord", "--bit-rate", "16000000", REMOTE],
                                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        # The file appears when recording starts. Captions count from here.
        end = time.monotonic() + 15
        while not droid.adb("shell", f"ls {REMOTE} 2>/dev/null || true").strip():
            if process.poll() is not None or time.monotonic() > end:
                process.kill()
                sys.exit(f"the phone does not record: {process.communicate()[0].decode(errors='replace').strip()}")
            time.sleep(0.1)
        scene = Scene()
        time.sleep(0.5)
        try:
            self.run(scene, fn)
        finally:
            length = scene.now()
            try:
                subprocess.run(
                    ["adb", "shell", "pkill -INT screenrecord || killall -INT screenrecord || true"],
                    capture_output=True,
                    timeout=10,
                )
            except Exception:
                pass
            try:
                process.wait(timeout=30)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)
        if length > LIMIT:
            sys.exit(f"{name} took {length:.0f} s, and the phone stops recording at 180. Split it into two clips.")
        droid.adb("pull", REMOTE, str(raw), timeout=300)
        droid.adb("shell", "rm", "-f", REMOTE)
        if size() != screen:
            sys.exit(f"the phone was turned during {name}. Turn it between clips.")
        draw(raw, scene, screen, length, dst)
        print("clip", dst)

    def chore(self, fn) -> None:
        """Run fn(scene) fast and unrecorded: steps the viewer knows already."""
        global SPEED
        old, SPEED = SPEED, 0.1
        try:
            self.run(Scene(), fn)
        finally:
            SPEED = old

    def run(self, scene: Scene, fn) -> None:
        try:
            fn(scene)
        except (Exception, SystemExit):
            droid.OUT = self.out
            try:
                droid.main(["shot", "error"])
            except BaseException:
                pass
            raise


DEMO = "am broadcast -a com.android.systemui.demo -e command "


def tidy(on: bool) -> None:
    """A status bar with a full battery and no notifications. Only on an emulator: it changes a setting."""
    if droid.adb("shell", "getprop", "ro.boot.qemu").strip() != b"1":
        return
    if on:
        steps = ("enter", "clock -e hhmm 1000", "battery -e level 100 -e plugged false", "notifications -e visible false")
        cmd = "settings put global sysui_demo_allowed 1; " + "; ".join(DEMO + step for step in steps)
    else:
        cmd = DEMO + "exit; settings put global sysui_demo_allowed 0"
    droid.adb("shell", cmd)


def main() -> None:
    global SPEED
    args = argparse.ArgumentParser(usage=__doc__)
    args.add_argument("story", type=lambda p: Path(p).resolve())
    args.add_argument("--fast", action="store_true")
    args.add_argument("--out", type=lambda p: Path(p).resolve(), default=Path("/tmp/android-video"))
    a = args.parse_args()
    SPEED = 0.1 if a.fast else 1.0
    sys.modules["droidkit"] = sys.modules["__main__"]  # a story that imports it gets this one, with its SPEED
    sys.path.insert(0, str(a.story.parent))
    spec = importlib.util.spec_from_file_location(a.story.stem, a.story)
    if spec is None or spec.loader is None:
        sys.exit(f"cannot load story module: {a.story}")
    story = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(story)
    out = a.out / a.story.stem
    tidy(True)
    try:
        story.run(Recorder(out))
    finally:
        tidy(False)
    demokit.join(out, a.out / f"{a.story.stem}.mp4")


if __name__ == "__main__":
    main()
