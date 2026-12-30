#!/usr/bin/env python3
"""Drive one Android phone or emulator with adb.

Usage: droid.py wait              until it has started
       droid.py ui                what is on screen: centre, text, kind
       droid.py tap TEXT          the one thing with exactly this text or description
       droid.py shot NAME         save NAME.png to $DROID_OUT (default /tmp/droid-shots)
With several devices, choose one with ANDROID_SERIAL.
"""

from __future__ import annotations

import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

OUT = Path(os.environ.get("DROID_OUT", "/tmp/droid-shots"))


def adb_try(*args: str, timeout: int = 60) -> subprocess.CompletedProcess[bytes]:
    return subprocess.run(["adb", *args], capture_output=True, timeout=timeout)


def adb(*args: str, timeout: int = 60) -> bytes:
    run = adb_try(*args, timeout=timeout)
    if run.returncode:
        sys.exit(f"adb {' '.join(args)}: {run.stderr.decode(errors='replace').strip()}")
    return run.stdout


def nodes(xml: str) -> list[tuple[int, int, str, str]]:
    """(x, y, text, kind) of everything on screen that has a text, or can be pressed."""
    found = []
    for node in ET.fromstring(xml).iter("node"):
        text = node.get("text") or node.get("content-desc") or ""
        coords = re.findall(r"-?\d+", node.get("bounds", ""))
        if len(coords) != 4:
            continue
        left, top, right, bottom = map(int, coords)
        if (text or node.get("clickable") == "true") and right > left and bottom > top:
            found.append(((left + right) // 2, (top + bottom) // 2, text, node.get("class", "").rsplit(".", 1)[-1]))
    return found


def screen() -> list[tuple[int, int, str, str]]:
    last_err = ""
    for _ in range(3):  # fails while something on screen still moves
        run = adb_try("exec-out", "uiautomator dump /dev/tty")
        dump = run.stdout.decode("utf-8", "replace")
        if run.returncode == 0 and "</hierarchy>" in dump:
            start = dump.find("<?xml")
            if start == -1:
                start = dump.find("<hierarchy")
            if start != -1:
                return nodes(dump[start:dump.index("</hierarchy>") + len("</hierarchy>")])
        last_err = (run.stderr.decode("utf-8", "replace").strip() or dump.strip())[:200]
        time.sleep(1)
    sys.exit(f"could not read the screen: {last_err}")


def main(argv: list[str]) -> None:
    match argv:
        case ["wait"]:
            adb("wait-for-device", timeout=300)
            end = time.time() + 300
            while adb("shell", "getprop", "sys.boot_completed").strip() != b"1":
                if time.time() > end:
                    sys.exit("it did not start in five minutes")
                time.sleep(2)
        case ["ui"]:
            for x, y, text, kind in screen():
                print(f"{x:5} {y:5}  {text!r}  {kind}")
        case ["tap", text]:
            places = {(x, y) for x, y, name, _ in screen() if name == text}
            if len(places) != 1:
                sys.exit(f"{len(places)} things are called {text!r}. See `ui`, then `adb shell input tap X Y`.")
            adb("shell", "input", "tap", *map(str, places.pop()))
        case ["shot", name]:
            if not name or Path(name).name != name or name in (".", ".."):
                sys.exit(f"unsafe screenshot name: {name!r}")
            png = adb("exec-out", "screencap", "-p")
            if not png.startswith(b"\x89PNG"):
                sys.exit("the phone sent no picture")
            out_dir = OUT.resolve()
            out_dir.mkdir(parents=True, exist_ok=True)
            dst = (out_dir / f"{name}.png").resolve()
            if dst.parent != out_dir:
                sys.exit(f"unsafe screenshot name: {name!r}")
            dst.write_bytes(png)
            print(dst)
        case _:
            sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
