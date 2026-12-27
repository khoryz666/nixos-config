# opencode

My global OpenCode config. It is the `opencode/` folder of
[nixos-config](https://github.com/khoryz666/nixos-config).

## Install

On NixOS, Home Manager installs OpenCode and links `opencode.json`, `cli.json`
and `skills/` into `~/.config/opencode`.

Elsewhere, link the whole folder. Move any existing `~/.config/opencode` away
first:

```bash
git clone git@github.com:khoryz666/nixos-config.git ~/nixos-config
mv ~/.config/opencode ~/.config/opencode.backup
ln -s ~/nixos-config/opencode ~/.config/opencode
```

The scripts of `pdf`, `pptx` and `xlsx` come from Anthropic. NixOS fetches
them. Elsewhere, fetch them once:

```bash
git clone https://github.com/anthropics/skills.git ~/code/anthropic-skills
ln -s ~/code/anthropic-skills/skills ~/.local/share/anthropic-skills
```

OpenCode reads `opencode.json`, `cli.json`, `skills/` and
`learned/` from `~/.config/opencode`. Press `/reload` if it is already running.

Update with `git -C ~/nixos-config pull`. Credentials are not in git; run
`opencode auth login` once. Off NixOS, source `env.sh` from your shell rc for
`EDITOR=hx` (NixOS sets it system-wide):

```bash
echo '. ~/.config/opencode/env.sh' >> ~/.bashrc
```

A fresh install needs nothing else. OpenCode supplies its own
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

| Skill | Does |
|---|---|
| `write` | Voice and look for everything the user reads. Plain black and white, diagrams over prose, varied sentence length, report voice and sentence templates in `references/` |
| `commit` | Small one-line Conventional Commits gated on checks, review feedback applied one item at a time |
| `security-review` | Read-only review of secrets, data flow, files, auth, dependencies and LLM risks |
| `drawio` | Box-and-arrow diagrams, mockups, posters and infographics, `.drawio.svg` for markdown |
| `ui` | Wireframes and boards for phone, desktop and terminal, decluttering existing screens |
| `zotero` | Audit a Zotero library against a report's citations, write JavaScript for edits |
| `playwright-screenshot` | Drive a web app, take screenshots, prove a fix before and after |
| `playwright-video` | Captioned demo videos with one clip per role, joined with ffmpeg |
| `odt` | Read and edit OpenDocument reports in place, with a backup, styles and citations kept |
| `android-screenshot` | Drive an Android app with adb, take screenshots, prove a fix before and after |
| `android-video` | Captioned demo videos of an Android app, with marked taps and title cards |
| `pull-request` | One branch per problem, steps to reproduce, before and after, scope and gain |
| `release` | Version, changelog, tag and a check of the download, also private source with public downloads |
| `research` | Find high-quality sources and file them in Zotero by question, each with its PDF and what to read, or answer a question from them |
| `recap` | What is done, what is left and the next step, in plain words |

Adapted from [anthropics/skills](https://github.com/anthropics/skills). The texts are here and shortened, the
scripts are used as they are.

| Skill | Does |
|---|---|
| `pdf` | Extract, merge, split, watermark, create, fill forms and OCR PDFs |
| `pptx` | Create, read, edit and template plain monochrome PowerPoint decks |
| `xlsx` | Create, read, edit and recalculate spreadsheets |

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

- `pdf`, `pptx`, `xlsx`: [anthropics/skills](https://github.com/anthropics/skills), Anthropic
- `drawio`: [jgraph/drawio-mcp](https://github.com/jgraph/drawio-mcp), © 2025 JGraph Ltd
