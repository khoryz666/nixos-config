# opencode

My global OpenCode config. It is the `opencode/` folder of
[nixos-config](https://github.com/khoryz666/nixos-config).

## Install

On NixOS, Home Manager installs OpenCode and links `opencode.json`, `cli.json`,
`agents/`, `commands/` and `skills/` into `~/.config/opencode`.

Elsewhere, link the whole folder. Move any existing `~/.config/opencode` away
first:

```bash
git clone git@github.com:khoryz666/nixos-config.git ~/code/nixos-config
mv ~/.config/opencode ~/.config/opencode.backup
ln -s ~/code/nixos-config/opencode ~/.config/opencode
```

OpenCode reads `opencode.json`, `cli.json`, `agents/`, `commands/`, `skills/` and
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
| `agents/tutor.md` | Tutor agent: explains and reviews, never edits. |
| `commands/learn.md` | `/learn <task>` — one step at a time. |
| `skills/` | Custom and vendored skills. |
| `learned/preferences.md` | Curated preferences loaded every session. |
| `scripts/reset.sh` | Export sessions, wipe local state, reinstall and relink. |
| `scripts/restore.sh` | Import a session backup, then delete it. |
| `THIRD_PARTY.md` | Vendored skill sources and licences. |

## Skills

- **`commit`** — small conventional commits; apply review feedback one item at a time.
- **`write`** — voice for every visible sentence: replies, docs, markdown,
  reports, slides. Report voice and slot templates in `references/`.
- **`security-review`** — read-only security review before releases.
- **`drawio`** — diagrams, mockups, posters and infographics.
- **`zotero`** — audit a Zotero library against a report's citations; write JS for edits.
- **`playwright-screenshot`** — drive a web app, take screenshots, prove a fix before/after.
- **`playwright-video`** — captioned demo videos: clips per role, desktop and phone, joined with ffmpeg.

Vendored from Anthropic's Apache-2.0 skills, adapted for OpenCode; see `THIRD_PARTY.md`.

- **`docx`** — create, read, edit and template Word documents.
- **`pdf`** — extract, merge, split, watermark, fill and OCR PDFs.
- **`pptx`** — create, read, edit and template PowerPoint decks.
- **`xlsx`** — create, read, edit and recalculate spreadsheets.
- **`skill-creator`** — draft, evaluate and improve skills.

## Use

Ask naturally, or force a skill with `@skill-id`.

- `/learn implement the login flow` — tutor mode.
- "Commit this as one focused commit."
- "Security-review the current diff."
- "Humanize this ODT report."
- "Make an A1 poster and export a PDF."

Ponytail adds `/ponytail`, `/ponytail-review`, `/ponytail-audit`,
`/ponytail-debt`, `/ponytail-gain` and `/ponytail-help`.

Each skill's `SKILL.md` has the detailed workflow.

## Reset

`scripts/reset.sh` exports every session to
`~/opencode-session-backup/<timestamp>/` (full transcripts, mode 700), then
removes the binary, data, state, cache, temp files and local config. On NixOS
it then restarts the Home Manager service to relink the config; elsewhere it
reinstalls OpenCode and links this folder back to `~/.config/opencode`.

It refuses to run with uncommitted changes in this folder or unpushed commits. Run it from a normal
terminal, not from inside OpenCode.

- `--dry-run` — print the plan, change nothing.
- `--out DIR` — choose the backup directory.
- `--force` — wipe even if some sessions fail to export.

Restore after logging in:

```bash
~/code/nixos-config/opencode/scripts/restore.sh ~/opencode-session-backup/<timestamp>
```

`restore.sh` imports every session into its original project directory when that
directory still exists, then deletes the backup directory and the empty parent.
If any import fails, it keeps the backup and exits non-zero.

## Add a skill

Add `skills/<name>/SKILL.md`; there is no install step. Do not duplicate an
OpenCode built-in.

## Prerequisites

Linux or macOS, OpenCode with a connected provider, `git`, `python3` and Node.js
(npm). Document skills install their Python/npm packages on demand.
Optional: draw.io Desktop for exports; LibreOffice for PDF and spreadsheet checks.

## License

MIT. The `drawio`, `docx`, `pdf`, `pptx`, `xlsx` and `skill-creator` skills are
Apache 2.0; see each skill's `LICENSE.txt` and `THIRD_PARTY.md`.
