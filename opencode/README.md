# opencode

My global OpenCode config. It is the `opencode/` folder of
[nixos-config](https://github.com/khoryz666/nixos-config).

## Install

On NixOS, Home Manager installs OpenCode, links `opencode.json`, `cli.json`
and `learned/preferences.md` into `~/.config/opencode`, links `skills/` to
`~/.agents/skills`, and installs `ponytail` into `~/.gemini/config/plugins/ponytail`
so Antigravity (`agy`) uses both the skills and Ponytail too.

Elsewhere, link the whole folder. Move any existing `~/.config/opencode` away
first:

```bash
git clone git@github.com:khoryz666/nixos-config.git ~/nixos-config
mv ~/.config/opencode ~/.config/opencode.backup
ln -s ~/nixos-config/opencode ~/.config/opencode
```

The scripts of `pdf`, `pptx` and `xlsx` live in the skill folders and use
open source libraries (`pypdf`, `pdfplumber`, `reportlab`, `pdf2image`,
`python-pptx`, `openpyxl`, `pandas`, `Pillow`, `defusedxml`, `lxml`,
`pytesseract`, `markitdown` and `pptxgenjs`) and system tools (`qpdf`, Poppler,
Tesseract, LibreOffice). NixOS installs them. Elsewhere, install them with pip,
npm and the system package manager.

OpenCode reads `opencode.json`, `cli.json` and `learned/` from
`~/.config/opencode`, and skills from `~/.agents/skills` (or `skills/` inside
`~/.config/opencode`). Press `/reload` if it is already running.

Update with `git -C ~/nixos-config pull`. Credentials are not in git; run
`opencode auth login` once. Off NixOS, source `env.sh` from your shell rc for
`EDITOR=hx` (NixOS sets it system-wide):

```bash
echo '. ~/.config/opencode/env.sh' >> ~/.bashrc
```

A fresh install needs nothing else. OpenCode supplies its own
skills (`opencode`, `report`, `browser`), and ponytail is fetched from npm.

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
| `lean-search` | Find the exact code to change in a large repo with grep-style search, reading few tokens |

The `pdf`, `pptx` and `xlsx` skills keep our own short texts and helper scripts,
built on open source libraries.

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
(npm). Install the document skills' Python and npm packages on demand unless
NixOS provides them. Optional: draw.io Desktop for exports; LibreOffice for PDF
and spreadsheet checks.

## License

MIT, except the skill below, which is Apache 2.0 and modified for personal use.
It keeps its `LICENSE.txt`.

- `drawio`: [jgraph/drawio-mcp](https://github.com/jgraph/drawio-mcp), © 2025 JGraph Ltd

`lean-search` is adapted from
[zishaan1911/antigravity-lean-search](https://github.com/zishaan1911/antigravity-lean-search).
