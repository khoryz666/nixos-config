#!/usr/bin/env python3
"""Self-test without a phone: a stand-in for adb, then a whole story to an mp4 (needs ffmpeg with libass)."""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import droidkit

ADB = r"""#!/usr/bin/env bash
case "$*" in
*uiautomator*) echo '<hierarchy><node text="Go" class="a.Button" clickable="true" bounds="[100,200][300,400]"/></hierarchy>' ;;
*"dumpsys window"*) echo " init=1080x2400 cur=1080x2400 app=1080x2300" ;;
*"screenrecord --bit"*) touch "$FAKE/recording"; while [ -e "$FAKE/recording" ]; do sleep 0.05; done ;;
*"pkill -INT screenrecord"*) rm -f "$FAKE/recording" ;;
*"ls /sdcard"*) ls "$FAKE/recording" 2> /dev/null || true ;;
"pull "*) cp "$FAKE/raw.mp4" "$3" ;;
*) echo "$*" >> "$FAKE/sent" ;;
esac
"""
STORY = """
def use(s):
    s.caption("Press <b>Go</b> {now} & wait")
    s.tap("Go")
    s.type_in("it's 5 $x")

def run(rec):
    rec.card("Title", "Under it")
    rec.chore(lambda s: s.tap("Go"))
    rec.clip("use", use)
"""


def probe(path: Path) -> tuple[int, int, float]:
    out = subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "stream=width,height:format=duration",
                                   "-of", "csv=p=0", str(path)], text=True).split()
    return *map(int, out[0].split(",")), float(out[1])


def main() -> None:
    assert droidkit.stamp(3725.5) == "1:02:05.50"
    assert droidkit.words("<b>Go</b> {x} &amp; y") == r"{\b1}Go{\b0} \{x\} & y"
    for screen in ((1080, 2400), (2400, 1080), (1600, 2560)):
        x, y, w, h = droidkit.place(*screen)
        assert x > 0 and x + w < 1920 and y + h < 1080 and abs(w / h - screen[0] / screen[1]) < 0.01, screen
    scene = droidkit.Scene()
    scene.captions, scene.taps = [[0, 1.5, "One"], [1.5, None, "Two"]], [(1, 540, 1200)]
    ass = droidkit.subtitles(scene, (1080, 2400), 4)
    assert "0:00:01.50,0:00:04.00,Caption,,0,0,0,,Two" in ass and r"\pos(1280,540)" in ass, ass

    if not shutil.which("ffmpeg"):
        print("ffmpeg missing: skipped the recording")
    else:
        with tempfile.TemporaryDirectory() as folder:
            tmp = Path(folder)
            (tmp / "adb").write_text(ADB)
            (tmp / "adb").chmod(0o755)
            (tmp / "story.py").write_text(STORY)
            # Shorter than the scene, as a phone sends it when nothing moves at the end.
            subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=red:s=1080x2400:r=5", "-t", "0.4",
                            "-pix_fmt", "yuv420p", str(tmp / "raw.mp4")], check=True)
            env = {**os.environ, "FAKE": folder, "PATH": f"{folder}:{os.environ['PATH']}"}
            subprocess.run([sys.executable, droidkit.__file__, str(tmp / "story.py"), "--fast", "--out", folder],
                           env=env, check=True, stdout=subprocess.DEVNULL)
            sent = (tmp / "sent").read_text()
            assert sent.count("input tap 200 300") == 2 and "input text 'it'\"'\"'s%s'" in sent, sent
            assert [p.name for p in sorted((tmp / "story").glob("*.mp4"))] == ["01-card.mp4", "02-use.mp4"]
            width, height, clip = probe(tmp / "story" / "02-use.mp4")
            assert (width, height) == (1920, 1080) and clip > 0.7, clip
            assert probe(tmp / "story.mp4")[2] > clip
    print("android-video selftest ok")


if __name__ == "__main__":
    main()
