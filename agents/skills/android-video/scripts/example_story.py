"""Template story: Android's own Settings app. Copy it next to the project, not into it.

One clip for each moment, in the order things happen. Chores do the steps the viewer knows already.
"""
import droid


def start_fresh(s):
    # Your own app: am force-stop PACKAGE, then monkey -p PACKAGE -c android.intent.category.LAUNCHER 1
    droid.adb("shell", "am", "start", "--activity-clear-task", "-a", "android.settings.SETTINGS")
    s.wait_for("Battery")


def battery(s):
    s.caption("How long will the phone last? <b>Settings</b> knows.")
    s.tap("Battery")
    s.wait_for("Battery Saver")
    s.caption("<b>Battery Saver</b> makes it last longer.")
    s.back()
    s.scroll()
    s.caption("There is more further down.")


def run(rec):
    rec.card("Battery", "Where to see it")
    rec.chore(start_fresh)
    rec.clip("battery", battery)
    rec.card("Settings, then Battery")
