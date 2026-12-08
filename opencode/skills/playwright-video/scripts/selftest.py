"""Self-test without a browser: caption timing; screencast frames → clip on canvas → join (needs ffmpeg)."""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import demokit  # noqa: E402

assert demokit.read_time("short") == 2.5
assert demokit.read_time("x" * 140) == 10
assert demokit.read_time("x", hold=4) == 4
assert "demo-cap" in demokit.OVERLAY_JS and "${hide" in demokit.OVERLAY_JS


def probe(path):
    out = subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "stream=width,height:format=duration",
                                   "-of", "csv=p=0", str(path)], text=True).split()
    w, h = map(int, out[0].split(","))
    return w, h, float(out[1])


if shutil.which("ffmpeg"):
    canvas = {"width": 192, "height": 108}
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        # A portrait "phone" frame shown for 1 s, then another for 1.5 s (frames only arrive on change)
        shots = []
        for i, color in enumerate(["red", "blue"]):
            jpg = tmp / f"f{i}.jpg"
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "lavfi", "-i", f"color=c={color}:s=82x172",
                            "-frames:v", "1", str(jpg)], check=True)
            shots.append((jpg, 100.0 + i))
        demokit.frames_to_clip(shots, 102.5, tmp / "01-a.mp4", canvas)
        w, h, dur = probe(tmp / "01-a.mp4")
        assert (w, h) == (192, 108), (w, h)
        assert 2.3 < dur < 2.7, dur
        demokit.frames_to_clip(shots[:1], 101.0, tmp / "02-b.mp4", canvas)
        mp4 = demokit.join(tmp, tmp / "out.mp4")
        assert 3.2 < probe(mp4)[2] < 3.8
        assert demokit.frames(mp4, every=1)
else:
    print("ffmpeg missing: skipped clip/join/frames")
print("playwright-video selftest ok")
