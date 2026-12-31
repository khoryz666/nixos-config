# agents

Shared AI agent configuration for OpenCode and Antigravity (`agy`), kept in the
`agents/` folder of [nixos-config](https://github.com/khoryz666/nixos-config).

## Layout

| Path | What |
|---|---|
| `agents/AGENTS.md` | Standing rules loaded every session in both OpenCode and `agy`. |
| `agents/skills/` | Shared Agent Skills (`SKILL.md` + helper scripts and references). |
| `agents/policy.json` | Single source of truth for shared MCP servers (`playwright`) and read/shell guardrails. |
| `agents/hooks/guard.py` | `agy` `PreToolUse` hook enforcing `agents/policy.json`. |
| `opencode/opencode.json` | OpenCode-only settings (formatter, compaction, watcher, `opencode-websearch`). |
| `opencode/cli.json` | OpenCode terminal settings (theme, sessions, tabs, diffs, alerts). |
| `opencode/env.sh` | Shell environment off NixOS (`EDITOR=hx`). |
| `modules/agents.nix` | Home Manager module projecting `agents/` and flake-pinned plugins into both harnesses. |

## How sync works

On NixOS, `modules/agents.nix` installs `opencode` and `playwright-mcp` and maps
one source into both harnesses:

- **Skills:** live symlink from `agents/skills/` to `~/.agents/skills` and
  `~/.config/opencode/skills`. Add, edit or delete a skill and both tools see it
  at once without rebuilding.
- **Rules:** live symlink from `agents/AGENTS.md` to
  `~/.config/opencode/AGENTS.md` and
  `~/.gemini/config/plugins/personal/rules/AGENTS.md`.
- **Plugins:** `ponytail` is pinned once in `flake.nix` and loaded from that
  same revision in both OpenCode (`${ponytail}/.opencode/plugins`) and `agy`
  (`~/.gemini/config/plugins/ponytail`). OpenCode adds `opencode-websearch`
  because `agy` searches natively.
- **MCP and guardrails:** `agents/policy.json` generates OpenCode's
  `mcp.servers` and `permissions` in `~/.config/opencode/opencode.json`, plus
  `mcp_config.json` and `hooks.json` inside `~/.gemini/config/plugins/personal/`.

Off NixOS, symlink the pieces into your harness config directories:

```bash
git clone git@github.com:khoryz666/nixos-config.git ~/nixos-config
mkdir -p ~/.agents ~/.config/opencode
ln -s ~/nixos-config/agents/skills ~/.agents/skills
ln -s ~/nixos-config/agents/AGENTS.md ~/.config/opencode/AGENTS.md
ln -s ~/nixos-config/opencode/cli.json ~/.config/opencode/cli.json
```

Credentials are never in git; run `opencode auth login` or `agy` sign-in once.
Off NixOS, source `opencode/env.sh` from your shell rc for `EDITOR=hx` and
install the Python/npm packages listed under Prerequisites.

## Skills

| Skill | Does |
|---|---|
| `write` | Voice and look for everything the user reads. Plain black and white, diagrams over prose, varied sentence length, report voice and sentence templates in `references/` |
| `commit` | Small one-line Conventional Commits gated on checks, review feedback applied one item at a time |
| `security-review` | Read-only review of secrets, data flow, files, auth, dependencies and LLM risks |
| `drawio` | Box-and-arrow diagrams, mockups, posters and infographics, `.drawio.svg` for markdown |
| `ui` | Wireframes, design boards and cross-project UI grammar (`references/patterns.md`), decluttering screens, Playwright MCP checks |
| `zotero` | Audit a Zotero library against a report's citations, write JavaScript for edits |
| `playwright-screenshot` | Drive a web app with Playwright MCP or Python `pwkit.py`, take screenshots, prove a fix before and after |
| `playwright-video` | Captioned demo videos with one clip per role, joined with ffmpeg |
| `odt` | Read and edit OpenDocument reports in place, with a backup, styles and citations kept |
| `android-screenshot` | Drive an Android app with adb, take screenshots, prove a fix before and after |
| `android-video` | Captioned demo videos of an Android app, with marked taps and title cards |
| `pull-request` | One branch per problem, steps to reproduce, before and after, scope and gain |
| `release` | Version, changelog, tag and a check of the download, also private source with public downloads |
| `research` | Find high-quality sources and file them in Zotero by question, each with its PDF and what to read, or answer a question from them |
| `recap` | What is done, what is left and the next step, in plain words |
| `lean-search` | Find the exact code to change in a large repo with grep-style search, reading few tokens |
| `pdf` | Extract, merge, split, watermark, create, fill forms and OCR PDFs |
| `pptx` | Create, read, edit and template plain monochrome PowerPoint decks |
| `xlsx` | Create, read, edit and recalculate spreadsheets |

## Add a skill

Add `agents/skills/<name>/SKILL.md`; there is no install step. Do not duplicate
a harness built-in.

## Prerequisites

Linux or macOS, `git`, `python3` and Node.js. On NixOS, `modules/software.nix`
and `modules/agents.nix` install `playwright-mcp`, Chromium, `pptxgenjs`,
LibreOffice, `qpdf`, Poppler, Tesseract and the Python document libraries
(`pypdf`, `pdfplumber`, `reportlab`, `pdf2image`, `python-pptx`, `openpyxl`,
`pandas`, `Pillow`, `defusedxml`, `lxml`, `pytesseract`, `markitdown`).

## License

MIT, except `drawio`, which is Apache 2.0 and modified for personal use
([jgraph/drawio-mcp](https://github.com/jgraph/drawio-mcp), © 2025 JGraph Ltd,
keeping its `LICENSE.txt`).

`lean-search` is adapted from
[zishaan1911/antigravity-lean-search](https://github.com/zishaan1911/antigravity-lean-search).
