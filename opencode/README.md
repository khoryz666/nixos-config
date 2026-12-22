# opencode

My global OpenCode config. It is the `opencode/` folder of
[nixos-config](https://github.com/khoryz666/nixos-config).

## Install

On NixOS, Home Manager installs OpenCode and links `opencode.json`, `cli.json`
and `skills/` into `~/.config/opencode`.

Elsewhere, link the whole folder. Move any existing `~/.config/opencode` away
first:

```bash
git clone git@github.com:khoryz666/nixos-config.git ~/code/nixos-config
mv ~/.config/opencode ~/.config/opencode.backup
ln -s ~/code/nixos-config/opencode ~/.config/opencode
```

OpenCode reads `opencode.json`, `cli.json`, `skills/` and
`learned/` from `~/.config/opencode`. Press `/reload` if it is already running.

Update with `git -C ~/code/nixos-config pull`. Credentials are not in git; run
`opencode auth login` once. Off NixOS, source `env.sh` from your shell rc for
`EDITOR=hx` (NixOS sets it system-wide):

```bash
echo '. ~/.config/opencode/env.sh' >> ~/.bashrc
```

A fresh install needs nothing outside this repo. OpenCode supplies its own
skills (`opencode`, `report`, `browser`); ponytail is fetched from npm;
`~/.claude` and `~/.agents` are not needed.

## Contents

| Path | What |
|------|------|
| `opencode.json` | Formatter, snapshots, compaction, permissions, ponytail. |
| `cli.json` | Terminal settings: ayu dark theme, sessions, tabs, diffs, alerts. |
| `env.sh` | Shell environment: `EDITOR=hx`. |
| `skills/` | Custom and adapted skills. |
| `learned/preferences.md` | Curated preferences loaded every session. |

## Skills

- **`commit`** — small conventional commits; apply review feedback one item at a time.
- **`write`** — voice for every visible sentence: replies, docs, markdown,
  reports, slides. Report voice and slot templates in `references/`.
- **`security-review`** — read-only security review before releases.
- **`drawio`** — diagrams, mockups, posters and infographics.
- **`ui`** — UI wireframes and boards for phone, desktop and terminal; declutter existing screens.
- **`zotero`** — audit a Zotero library against a report's citations; write JS for edits.
- **`playwright-screenshot`** — drive a web app, take screenshots, prove a fix before/after.
- **`playwright-video`** — captioned demo videos: clips per role, desktop and phone, joined with ffmpeg.

Adapted from [anthropics/skills](https://github.com/anthropics/skills) and modified for personal use.

- **`docx`** — create, read, edit and template Word documents.
- **`pdf`** — extract, merge, split, watermark, fill and OCR PDFs.
- **`pptx`** — create, read, edit and template PowerPoint decks.
- **`xlsx`** — create, read, edit and recalculate spreadsheets.

## Use

Ask naturally, or force a skill with `@skill-id`.

- "Commit this as one focused commit."
- "Security-review the current diff."
- "Humanize this ODT report."
- "Make an A1 poster and export a PDF."

Ponytail adds `/ponytail`, `/ponytail-review`, `/ponytail-audit`,
`/ponytail-debt`, `/ponytail-gain` and `/ponytail-help`.

Each skill's `SKILL.md` has the detailed workflow.

## Add a skill

Add `skills/<name>/SKILL.md`; there is no install step. Do not duplicate an
OpenCode built-in.

## Prerequisites

Linux or macOS, OpenCode with a connected provider, `git`, `python3` and Node.js
(npm). Document skills install their Python/npm packages on demand.
Optional: draw.io Desktop for exports; LibreOffice for PDF and spreadsheet checks.

## License

MIT, except the skills below, which are Apache 2.0 and modified for personal use.
Each keeps its `LICENSE.txt`.

- `docx`, `pdf`, `pptx`, `xlsx`: [anthropics/skills](https://github.com/anthropics/skills), Anthropic
- `drawio`: [jgraph/drawio-mcp](https://github.com/jgraph/drawio-mcp), © 2025 JGraph Ltd
