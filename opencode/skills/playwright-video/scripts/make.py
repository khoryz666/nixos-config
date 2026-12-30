"""Record a story and join its clips.

  pw make.py STORY.py [--fast] [--out DIR]

STORY.py defines run(rec) and may set SIZE (default 1600x900), SCALE (1; 2 for phone), START_URL
and CANVAS (default 1920x1080; every clip is fitted and centered on it).
--fast runs at 0.1x waits for a dry run. Output: DIR/<story>/NN-*.mp4 clips and DIR/<story>.mp4.
"""
import argparse
import importlib.util
import os
import sys
from pathlib import Path

args = argparse.ArgumentParser()
args.add_argument("story")
args.add_argument("--fast", action="store_true")
args.add_argument("--out", type=lambda p: Path(p).resolve(), default=os.environ.get("DEMO_OUT", "/tmp/playwright-video"))
a = args.parse_args()
if a.fast:
    os.environ["DEMO_SPEED"] = "0.1"

sys.path.insert(0, str(Path(__file__).resolve().parent))
from playwright.sync_api import sync_playwright  # noqa: E402
import demokit  # noqa: E402

story = Path(a.story).resolve()
sys.path.insert(0, str(story.parent))  # the story may import its own helpers
spec = importlib.util.spec_from_file_location(story.stem, story)
if spec is None or spec.loader is None:
    sys.exit(f"cannot load story module: {story}")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

size = getattr(mod, "SIZE", {"width": 1600, "height": 900})
scale = getattr(mod, "SCALE", 1)
out = Path(a.out) / story.stem
with sync_playwright() as p:
    browser = demokit.launch(p)
    try:
        mod.run(demokit.Recorder(browser, out, size, scale, getattr(mod, "START_URL", "about:blank"),
                                 canvas=getattr(mod, "CANVAS", demokit.CANVAS)))
    finally:
        browser.close()
demokit.join(out, Path(a.out) / f"{story.stem}.mp4")
