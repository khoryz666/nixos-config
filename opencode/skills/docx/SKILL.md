---
name: docx
description: "Use to create, read, edit or manipulate Word documents (.docx) or templates (.dotx): reports, memos, letters, tables of contents, headings, page numbers, images, find-and-replace, tracked changes or comments. Not for PDFs, spreadsheets or Google Docs."
license: Complete terms in LICENSE.txt
---

# docx

Words follow the `write` skill. Paths are relative to this skill's directory.

| Task | Approach |
|---|---|
| Create | `docx` (npm) script |
| Edit | unpack, edit `word/document.xml`, zip. docx-js cannot open files |
| Read | `pandoc -t markdown file.docx` |

## Look

Plain black on white unless the user or template says otherwise. One font
(Arial or the template's), black headings set apart by size and weight, no
coloured text, shading or decorative rules. Tables get thin grey borders and a
bold header row. Colour only where it aids reading.

## docx-js gotchas

Preinstalled. `npm install docx` only if `require` fails.

- Page size defaults to A4. US Letter is `{ width: 12240, height: 15840 }` DXA
  (1440 = 1 in).
- Landscape takes portrait dimensions plus `PageOrientation.LANDSCAPE`.
- Tables need `columnWidths` on the table and `width` on every cell, both
  `WidthType.DXA`, summing to the table width. Percentages break Google Docs.
- Shading uses `ShadingType.CLEAR`. `SOLID` renders black.
- Lists use a `numbering` config with `LevelFormat.BULLET`, never a literal `•`.
- `ImageRun` needs `type`. `PageBreak` goes inside a `Paragraph`. Never `\n`,
  use separate paragraphs.
- Style every heading level used in `styles.default`, each with its own font,
  `spacing.before`, `spacing.after` and `keepNext`. Built-ins set none.
- TOC needs built-in `HeadingLevel.*` or `outlineLevel` on custom styles.
- Horizontal rules are a paragraph bottom border, not a table.
- Right-aligned text on the same line uses `PositionalTab` with
  `PositionalTabAlignment.RIGHT` and optional `PositionalTabLeader.DOT`.

## Verify

```bash
zip -d out.docx '*/' >/dev/null || true   # folder entries make Word refuse cloud-opened files
python scripts/office/soffice.py --headless --convert-to pdf out.docx
pdftoppm -jpeg -r 100 out.pdf page && ls page-*.jpg   # then view each image
```

## Edit

```bash
python scripts/office/soffice.py --headless --convert-to docx file.doc   # legacy .doc only
python3 -c "import sys,zipfile; zipfile.ZipFile(sys.argv[1]).extractall('unpacked')" doc.docx   # not unzip, which restores symlinks
python scripts/merge_runs.py unpacked/   # join split runs so text is findable
# edit unpacked/word/document.xml in place without reformatting
(cd unpacked && rm -f ../out.docx && zip -XrDy ../out.docx .)
python scripts/office/validate.py out.docx --original doc.docx [--author NAME] [--auto-repair]
```

### Tracked changes

- Wrap runs in `<w:ins>` or `<w:del>` with `w:id`, `w:author`, `w:date`. Deleted
  text is `<w:delText>`.
- A deleted paragraph mark (`<w:pPr><w:rPr><w:del .../></w:rPr></w:pPr>`, first
  child of `rPr`) merges the paragraph into the next. Deleting a paragraph is
  that plus `<w:del>` around every run.
- Validate with `--author` to catch untracked edits.
- `python scripts/accept_changes.py in.docx out.docx` gives a clean copy. It and
  `pandoc --track-changes=accept` can leave an empty paragraph where one was
  deleted. That is a view artifact. Check deletions in the XML.

### Comments

```bash
python scripts/comment.py unpacked/ "Cap is too low" --author "$NAME" --initials "$INITIALS"            # when also editing document.xml
python scripts/comment.py unpacked/ "Agreed" --parent 0 --author "$NAME" --initials "$INITIALS"
python scripts/comment.py in.docx "Cap is too low" -o out.docx --author "$NAME" --initials "$INITIALS"
```

`NAME` is the user's, from `git config user.name` or asked for, never the
agent's. It writes all six comment parts and prints the range markers to place in
`document.xml`. The comment stays invisible until they are placed.

## Dependencies

`docx` (npm), `pandoc`, LibreOffice, `pdftoppm`.
