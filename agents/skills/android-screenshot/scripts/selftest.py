#!/usr/bin/env python3
"""Self-test: read a screen, tap by text and take a picture, with a stand-in for adb."""

from __future__ import annotations

import contextlib
import io
import tempfile
from pathlib import Path

import droid

SCREEN = b"""<?xml version='1.0' encoding='UTF-8'?><hierarchy rotation="0">
<node text="" class="android.widget.FrameLayout" clickable="false" bounds="[0,0][1080,2400]">
<node text="Save &amp; close" class="android.widget.Button" clickable="true" bounds="[100,200][300,400]"/>
<node text="" content-desc="Back" class="android.widget.ImageButton" clickable="true" bounds="[0,0][100,100]"/>
<node text="Row" class="android.widget.TextView" clickable="false" bounds="[0,500][100,600]"/>
<node text="Row" class="android.widget.TextView" clickable="false" bounds="[0,600][100,700]"/>
<node text="gone" class="android.widget.TextView" clickable="false" bounds="[0,0][0,0]"/>
</node></hierarchy>UI hierchary dumped to: /dev/tty"""


def main() -> None:
    sent = []

    def adb(*args: str, timeout: int = 0) -> bytes:
        sent.append(args)
        return SCREEN if "uiautomator" in args[-1] else b"\x89PNG data"
    droid.adb = adb

    assert droid.screen() == [(200, 300, "Save & close", "Button"), (50, 50, "Back", "ImageButton"),
                              (50, 550, "Row", "TextView"), (50, 650, "Row", "TextView")]
    droid.main(["tap", "Save & close"])
    assert sent[-1] == ("shell", "input", "tap", "200", "300")
    try:
        droid.main(["tap", "Row"])
    except SystemExit as stop:
        assert "2 things" in str(stop)
    else:
        raise AssertionError("tapped one of two")
    with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
        droid.OUT = Path(tmp) / "shots"
        droid.main(["shot", "before"])
        assert (droid.OUT / "before.png").read_bytes() == b"\x89PNG data"
    print("android-screenshot selftest ok")


if __name__ == "__main__":
    main()
