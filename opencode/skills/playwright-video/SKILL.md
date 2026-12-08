---
name: playwright-video
description: >-
  Record captioned demo / walkthrough videos of a web app with Playwright:
  one clip per role and moment, title cards, cursor, off-camera setup, joined
  into an mp4 with ffmpeg. Use for "demo video", "walkthrough", "screencast",
  "record the flow", "training video".
---

# playwright-video

Builds on the `playwright-screenshot` skill: run everything with its `scripts/pw`,
explore pages with its `probe` first. Needs `ffmpeg`.

```bash
PW=~/.config/opencode/skills/playwright-screenshot/scripts/pw
KIT=~/.config/opencode/skills/playwright-video/scripts
cp $KIT/example_story.py /tmp/demo/my_story.py      # write the story outside the repo
$PW $KIT/make.py /tmp/demo/my_story.py --fast       # dry run, 0.1x waits
$PW $KIT/make.py /tmp/demo/my_story.py              # real run → /tmp/playwright-video/my_story.mp4
$PW $KIT/demokit.py frames /tmp/playwright-video/my_story.mp4 10   # contact sheets: look before handing over
```

A story defines `run(rec)`: `rec.clip(name, fn, size=, scale=)` records one
browser context with Chrome's screencast (real device pixels) and fits it,
centered, on a 1920x1080 canvas, so desktop and phone clips mix in one video.
`rec.chore(fn)` runs fast and unrecorded. Helpers in `demokit`: `caption`,
`title_card`, `click` (cursor + outline), `show`, `type_in`, `scroll_to`, `wait`.
`DEMO_HIDE='css selector'` hides dev-only widgets.

## Plan the story first
- Ask who it is for. For existing users, show only what is new; do the known
  steps as chores and say so on a title card ("entered as usual").
- Tell it in time order across roles. After each hand-off, cut to the next role
  and show **where and when** it reaches them (a list entry, a badge, a
  notification). Include "nothing yet" moments when that is the point.
- One clip per role per moment, each opening with a title card `Step N · Role · what`.
- Captions: plain words, one idea each, `<b>` the UI label. End with a summary card.
- Several stories (e.g. a flow video and a per-role tour): run them in order on
  the same data, or seed the second one with chores.
- A role tour opens with onboarding: sign in (and where "forgot password" is),
  the menu, then install steps per device (computer, Android, iPhone) on title
  cards, since browser menus can't be recorded. Assume the account exists.

## Build it
- Reset to known data before every real run (local or throwaway only). Snapshot
  the DB after a long first story to retry the next one fast.
- Explore each screen with `probe`/screenshots and read the component labels
  before writing locators. Dry-run with `--fast` until it passes end to end.
- Check results through state, not text: e.g. poll the DB for the status after
  a submit. Words like "Costing done" also appear in dialogs and lists.
- Phone: `SIZE` about 412x860 with `SCALE = 2`; it fills the canvas height.
  Captions move to the top; menus hide the sidebar, so wait for elements as
  `attached`. Don't use Playwright's `record_video` with a 2x scale: it draws the
  page small in the top-left corner.

## Gotchas
- Fast chores outrun the UI: wait for edit mode, assert input values before
  saving (`expect(loc).to_have_value`), wait for buttons to be enabled.
- Some data loads only when its tab opens; open the tab before acting on it.
- `.first` can be a hidden duplicate: `page.locator(":is(a,button):visible", has_text=...)`.
  Button-looking links are `a`.
- Clearing a number field can fire a validation toast; `type_in` selects all instead.
- A failure saves `error.png` in the output folder. A failed run leaves half-made
  data behind: reset before the next run.
