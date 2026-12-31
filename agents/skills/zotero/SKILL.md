---
name: zotero
description: >-
  Inspect a local Zotero library and its citations in an ODT report, and write
  Zotero JavaScript for the user to run when items must change. Use for Zotero
  items, collections, duplicates, uncited or missing references, or citation
  fields in a LibreOffice report.
---

# zotero

The tool for keeping and citing sources. What to look for and what to trust is in
the `research` skill.

Read the library, let the user change it. Zotero keeps `~/Zotero/zotero.sqlite`
open, so writing to it corrupts caches. Scripts in `<skill>/scripts` (where
`<skill>` is this skill's directory) read a copy with WAL. Refer to items by
8-character key.

| Task | Command |
|---|---|
| report vs collection | `audit.py report.odt "Collection"` (exit 1 on problems) |
| inspect items | `show.py KEY...` |
| a collection as a reading list | `show.py --collection "Parent/Child"` (exit 1 when a PDF is missing) |
| what the user changed | `show.py --recent [MINUTES]` |
| add a citation | `cite.py in.odt out.odt "ANCHOR" KEY...` |
| change the library | copy `template.js`, write calls under `// --- changes` |
| anything else | `zotlib.load(zotlib.connect())` gives every item with fields, creators, collections, parent, children, trash flag |

## Audit

`audit.py` reports cited but not filed, filed but not cited, filed in the root,
duplicates by title, DOI or ISBN, orphan attachments, `[?]` or stale citation
text, and manual bibliography entries. "Filed twice" is a note. Rerun after
every user change.

## Citing

```
read attachment ──▶ back up .odt ──▶ cite.py backup → original ──▶ LibreOffice opens?
                                                                       │
                       rerun audit.py ◀── user runs Zotero > Refresh ◀─┘
```

Confirm the attachment states the claim before citing. The anchor is raw
`content.xml` text occurring once. The citation lands right after it as ` [?]`.

## Editing

- The user runs scripts in **Tools > Developer > Run JavaScript** with **Run as
  async function** ticked.
- `template.js` helpers are `item`, `collection("A/B")`, `folder("A/B")` (makes
  what is missing), `person`, `org`, `create`, `pdf(item, "/abs/file.pdf")`,
  `note(item, html)`, `update`, `attach` (gives a lone PDF its parent) and `move`.
  Each throws on a missing key, skips done work and logs one line, so a script that
  stopped halfway can be run again.
- Everything goes in one script, so the user pastes once.
- Save to a file, run `node --check` on it wrapped in `(async()=>{…})`, give the
  user the path and what it changes. Afterwards run `show.py --recent`.
- Merging and trashing stay manual (select both, **Merge Items**), which keeps
  attachments.
