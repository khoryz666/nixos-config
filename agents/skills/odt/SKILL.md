---
name: odt
description: >-
  Create, read or edit OpenDocument text files (.odt) such as reports, manuals
  and proposals, keeping styles, citations and the user's wording. Use when a
  .odt is the input or output, or for a document with no format named by a user
  who prefers open formats. Not for .docx.
---

# odt

Words follow the `write` skill. Citations follow the `zotero` skill. `<skill>`
is this skill's directory.

| Task | Command |
|---|---|
| read | `python3 <skill>/scripts/odt.py text FILE [WORDS]` |
| change words | `python3 <skill>/scripts/odt.py replace FILE OLD NEW` |
| add a paragraph | `python3 <skill>/scripts/odt.py after FILE ANCHOR NEW` |
| create | `pandoc draft.md -o out.odt --reference-doc template.odt` |
| see the pages | `soffice --headless --convert-to pdf FILE`, then `pdftoppm -r 60 -png` |

`pandoc` and `pdftoppm` may be missing. With Nix, prefix the command with
`nix shell nixpkgs#pandoc nixpkgs#poppler-utils -c`.

## Editing

- Start from the user's text. Change what was asked or is out of date, and
  match the sentences around it. Never rewrite a paragraph to improve it unless
  asked.
- `odt.py` saves a copy in `.backup/` beside the file at every change, and stops
  when the file is open in LibreOffice. Ask the user to close it, never delete
  the lock file. Keep the backups.
- `OLD` and `ANCHOR` must occur once. Take a longer piece when they do not.
- A citation or field is never replaced. Change the words on each side of it,
  and add citations with the `zotero` skill.
- Tables, images and page layout are outside `odt.py`. Edit `content.xml` with a
  small script on a copy, and keep `mimetype` first and uncompressed in the zip.
- Never go through `.docx` and back. It loses citations and styles.

## Creating

Take the user's template or their last document as `--reference-doc`, so the
styles are theirs. Without one, keep the plain look of the `write` skill. ODT
documents stay plain and outside Open Artifacts.

## Check

1. `odt.py text FILE "new words"` shows the change once.
2. Export to PDF and look at every changed page. If the export fails, try the
   backup too, because LibreOffice can fail on a document that was fine.
3. After changing a heading or a caption, tell the user to run **Tools > Update >
   Indexes and Tables**.
4. Report what changed, by section, and where the backup is.
