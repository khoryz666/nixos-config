---
name: android-video
description: >-
  Record captioned demo or walkthrough videos of an Android app on a phone or
  emulator with adb: clips, title cards, marked taps, off-camera setup, joined
  into an mp4 with ffmpeg. Use for "demo video of the app", "record the phone",
  "Android walkthrough" or "screencast of the app".
---

# android-video

Builds on `android-screenshot`, whose rules on devices and private data hold here
too, and shares its canvas with `playwright-video`. All three skills must be
installed side by side. Needs `adb`, Python and `ffmpeg` with libass. Captions and
cards follow the `write` skill. `<skill>` is this skill's directory.

```bash
KIT=<skill>/scripts
mkdir -p /tmp/demo && cp $KIT/example_story.py /tmp/demo/my_story.py   # stories live outside the repo
python3 <skill>/../android-screenshot/scripts/droid.py ui              # the texts to tap
python3 $KIT/droidkit.py /tmp/demo/my_story.py --fast                  # dry run
python3 $KIT/droidkit.py /tmp/demo/my_story.py                         # /tmp/android-video/my_story.mp4
python3 <skill>/../playwright-video/scripts/demokit.py frames /tmp/android-video/my_story.mp4 2
```

The last line makes contact sheets. View them before handing the video over.

```
story.run(rec)
  ├─ rec.card(title, sub)       black card between clips
  ├─ rec.chore(fn)              fast, unrecorded setup
  └─ rec.clip(name, fn)         fn(s) is recorded, then captions and taps are drawn on it
```

| In a clip | Does |
|---|---|
| `s.caption("Press <b>Save</b>")` | shows it until the next one, and waits long enough to read |
| `s.tap("Save")`, `s.tap((x, y))` | marks the place, then taps |
| `s.type_in("text")` | types into the field in focus, plain ASCII only |
| `s.scroll(0.5)`, `s.back()` | scrolls by a share of the screen, negative is up |
| `s.wait_for("Saved")`, `s.wait(1)` | waits for a text, or for seconds |
| `droid.adb("shell", ...)` | anything else |

Captions stand beside an upright phone and under one on its side, never on the
app.

## Story

- Ask who it is for. Existing users see only what is new, and the rest is a chore.
- One clip for each moment, in the order things happen, under three minutes each.
- A caption carries one idea, with `<b>` on the name of the button. Say it before
  the tap, not after.
- End on the result, then a card that sums it up.

## Build

- Prefer an emulator. There the status bar is tidied by itself, with a full
  battery and no notifications. On a real phone ask first, and have the user turn
  on Do Not Disturb.
- Begin with a chore that puts the app in a known state. Clear its data only on
  an emulator, and close what the last run left open.
- Check the result in the app's data, not only on screen.
- With web clips in the same video, make both, put the numbered clips in one
  folder in order and call `demokit.join(folder, "out.mp4")`.

## Gotchas

- `tap` and `wait_for` need the exact text, once on screen. Scroll first when it is
  further down. For two rows with one name, tap a place.
- A screen that never stops moving cannot be read for texts. Tap places there.
- Password and bank screens record black. Android does that on purpose.
- Turn the phone between clips, never in one.
- No sound is recorded.
- A failure saves `error.png` beside the clips. Look at it first.
