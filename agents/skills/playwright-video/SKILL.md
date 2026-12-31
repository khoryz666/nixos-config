---
name: playwright-video
description: >-
  Record captioned demo / walkthrough videos of a web app with Playwright:
  one clip per role and moment, title cards, cursor, off-camera setup, joined
  into an mp4 with ffmpeg. Use for "demo video", "walkthrough", "screencast",
  "record the flow", "training video".
---

# playwright-video

Builds on `playwright-screenshot`. Run everything with its `scripts/pw`, and
explore pages first with Playwright MCP (`browser_snapshot`) or `probe`. Needs
`ffmpeg`. Captions and cards follow the `write` skill. `<skill>` is this
skill's directory.

```bash
KIT=<skill>/scripts                                 # this skill's directory
PW=<skill>/../playwright-screenshot/scripts/pw
mkdir -p /tmp/demo && cp $KIT/example_story.py /tmp/demo/my_story.py      # stories live outside the repo
$PW $KIT/make.py /tmp/demo/my_story.py --fast       # dry run, 0.1x waits
$PW $KIT/make.py /tmp/demo/my_story.py              # → /tmp/playwright-video/my_story.mp4
$PW $KIT/demokit.py frames /tmp/playwright-video/my_story.mp4 10   # contact sheets, view before handing over
```

```
story.run(rec)
  ├─ rec.chore(fn)              fast, unrecorded setup
  └─ rec.clip(name, fn, size=, scale=)
        └─ screencast ──▶ centred on 1920x1080 ──▶ joined mp4
```

`demokit` helpers are `caption`, `title_card`, `click` (cursor and outline),
`show`, `type_in`, `scroll_to`, `wait`. `DEMO_HIDE='css'` hides dev widgets.
Cards are black with white text. Cursor and click outline are the only colour.

## Story

- Ask who it is for. Existing users see only what is new. Known steps run as
  chores, with a title card saying so.
- Time order across roles. After each hand-off, cut to the next role and show
  where and when it reaches them. Include "nothing yet" moments when that is
  the point.
- One clip per role per moment, each opening with a card `Step N: Role`.
- Captions carry one idea each, `<b>` the UI label. End with a summary card.
- Several stories run in order on the same data, or the later one seeds with
  chores.
- A role tour opens with sign-in, the menu, and install steps per device on
  cards. Assume the account exists.

## Build

- Reset to known data before every real run, local or throwaway only. Snapshot
  the DB after a long first story.
- Read component labels with `probe` before writing locators. Dry-run `--fast`
  until it passes end to end.
- Check results through state, such as polling the DB, not page text.
- Phone clips use about 412x860 at `SCALE = 2`. Captions move to the top. Wait
  for menu elements as `attached`. Never Playwright's `record_video` at 2x.

## Gotchas

- Fast chores outrun the UI. Wait for edit mode, assert input values with
  `expect(loc).to_have_value`, wait for enabled buttons.
- Some data loads only when its tab opens.
- `.first` can be hidden. Use `page.locator(":is(a,button):visible", has_text=...)`.
- Clearing a number field can fire a toast. `type_in` selects all instead.
- A failure saves `error.png` and leaves half-made data. Reset before rerunning.
