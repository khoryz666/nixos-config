---
name: android-screenshot
description: >-
  Drive an Android app on a phone or emulator with adb: install, tap through,
  screenshot, prove a fix before and after. Use for "try it on the phone",
  "screenshot the app", "emulator" or checking an Android change for real.
---

# android-screenshot

`D` stands for `python3 <skill>/scripts/droid.py`, where `<skill>` is this
skill's directory. It needs `adb`, from the project's dev shell or the Android
platform tools.

```bash
D wait                       # until the phone or emulator has started
adb install -r app-debug.apk
adb shell monkey -p PACKAGE -c android.intent.category.LAUNCHER 1
D ui                         # what is on screen, with where to tap
D tap "Settings"
adb shell input text 'hello%sworld'        # %s is a space
adb shell input swipe 540 1800 540 600 300 # scroll down
D shot after                 # prints the path. View it before reporting
```

## Which device

- Prefer an emulator, because its data is made up. On the user's own phone, ask
  before installing, and never clear, uninstall or change settings there.
- With both connected, set `ANDROID_SERIAL` from `adb devices`.
- Without a screen, start one with `emulator -avd NAME -no-window -no-audio
  -no-boot-anim -no-snapshot` in the background. Try `-gpu host` when it dies or
  draws nothing, and `-gpu swiftshader_indirect` when there is no graphics card.
- Stop only the emulator you started, with `adb -s SERIAL emu kill`.

## Rules

- Read `ui` before every tap by position. Positions differ between phones.
- Wait for a text to appear in `ui`, not for a number of seconds.
- Check the result in the app's data or log as well as on screen, such as
  `adb shell run-as PACKAGE` for a debug build or `adb logcat -d --pid=PID`.
- Crop out or avoid notifications, names and account numbers of a real person.

## Before and after a fix

1. Build both versions and keep both APKs.
2. Start each from the same state: `adb shell pm clear PACKAGE` on the emulator,
   then the same data and the same steps, from one script.
3. Take `before` with the old APK and `after` with the new one, at the same
   screen. A pair that looks the same proves nothing, so find the screen that
   shows the bug.
