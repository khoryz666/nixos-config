---
name: lean-search
description: >-
  Find the exact code to change in a large or unfamiliar repo with grep-style
  search, reading as few tokens as possible. Use before editing code, or for a
  bug, feature or hotfix in a codebase you do not know yet.
---

# lean-search

`find` means `python3 <skill>/scripts/find.py`, where `<skill>` is this skill's
directory. It uses ripgrep when installed and pure Python otherwise. It counts
hits first, prints lines only when there are 15 or fewer, skips noise dirs, test
files and lockfiles, and cuts long lines.

```bash
find -F "Invalid token format"
find -w X src
find "(def|function|class|interface|type|func|fn) X\b|\bX\s*[:=]\s*(async\s*)?\(" src
find --files "*auth*" src
find --outline src/auth/token.py
```

| Need | Add |
|---|---|
| Literal text | `-F "text"` |
| Whole word | `-w` |
| Narrow | a sub-PATH, `-g "*.ts"` or `-t py` |
| Tests too | `--tests` |
| Context | `-C 2`, only when hits are few |

Only fall back to `rg` or `grep` without the script with `-c` or `-l` first, a
scoped path, and `-m 5 --max-columns 160`.

## Rules

- Count before you read. When the output shows counts, narrow until there are
  15 hits or fewer. Do not open files yet.
- Read ranges, not files. Run `--outline` first, then read only the target
  lines. Never read a whole file over 150 lines, and never read the same range
  twice.
- Stop when the target and its direct callers are confirmed.
- Never list or search `node_modules`, `dist`, `build`, `vendor`, `.git`,
  lockfiles or generated files. Never run `ls -R`, `tree` or `find .` at the
  repo root.
- Pipe test and build output through `| tail -30`, and never dump full logs.
- Report in a few lines: file and lines changed, cause or approach, test command
  and result. Do not paste the diff unless asked.

## Procedure

1. Pull an anchor out of the request. Prefer a stack-trace file and line, an
   exact error, log or UI string, a function, class, route or config key, or a
   similar feature to copy. With no anchor in a large repo, ask one question
   (error text, file, screen) instead of exploring.
2. Orient only when the layout is unknown. Read the first 40 lines of
   `AGENTS.md`, `GEMINI.md` or `README.md`, and list the top level plus one
   relevant directory, never recursively.
3. Search, narrowing until there are 15 hits or fewer.
4. Read minimally. Outline the file, then read the target function. Read callers
   only when the change affects a signature, return value or behaviour they
   rely on.
5. For bugs, trace backwards from the symptom one hop at a time. Check history
   first for regressions with `git log --oneline -S "text" -- path | head -5`,
   `git show --stat SHA` and `git show SHA -- file`.
6. Edit the smallest exact chunk. Replace only the changed lines plus enough
   context to be unique, and group one file's changes into one edit. Match the
   existing style. Do not reformat, reorder imports or tidy untouched code, and
   do not re-read a file after a successful edit.
7. Verify narrowly. Run one targeted test piped through `| tail -30`, and lint
   or type-check only the changed files.
