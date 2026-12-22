---
name: xlsx
description: "Use when a spreadsheet file is the main input or output: open, read, edit, fix, create or convert .xlsx, .xlsm, .xltx, .csv or .tsv files, add formulas, formatting or charts, or clean messy tabular data. Not when the deliverable is a Word document, HTML report, script, database or Google Sheets."
license: Complete terms in LICENSE.txt
---

# xlsx

Labels and captions follow the `write` skill. Paths are relative to this
skill's directory. `openpyxl`, `pandas` and `markitdown` are preinstalled.

| Task | Approach |
|---|---|
| Create or edit with formulas | `openpyxl` |
| Bulk data | `pandas` |
| Quick look | `markitdown file.xlsx` (no coordinates, don't plan edits from it) |
| Read a model | two `load_workbook` passes |

## Every output

- Plain look. One font (Arial), black text, bold headers, thin grey borders, no
  fills. Colour only where it aids reading or a convention below needs it.
- Zero formula errors. To blame an inherited error, show it in the original
  loaded with `data_only=True`.
- Formulas, never hardcoded results (`=SUM(B2:B9)`).
- Follow the spec literally, including tab names, headers and formulas.
- Label every assumption and hardcoded number in a comment or adjacent cell,
  with a real source or "from the user".
- A workbook for someone to fill in gets a short legend and one example row.
  Never add one to a file you were asked to edit.
- An existing file's conventions override all of this. Write only to its input
  cells and leave its formulas alone.

## Recalculate

openpyxl stores formulas without values, so they read as `None` until
recalculated.

```bash
python scripts/recalc.py out.xlsx [timeout]   # default 30 s
```

- JSON gives `status` (`success` or `errors_found`), `total_errors` and
  `error_summary`. Trust `total_errors` over the list length.
- An `error` key means nothing ran and is the only non-zero exit.
  `errors_found` exits 0.
- Clean is not correct. Check 2 or 3 formulas pull the right values before
  filling a grid.
- `not_computed` lists formulas LibreOffice cannot evaluate (missing functions,
  external links). They keep old values and dependents show `#NAME?`. Tell the
  user. After editing sheet XML, delete each changed formula's `<v>`.

## Formulas

- Prefer `SUMIFS`, `INDEX`, `MATCH`, `IFERROR`, `SUMPRODUCT`.
- `TEXTJOIN`, `CONCAT`, `IFS`, `SWITCH`, `MAXIFS`, `MINIFS` need the `_xlfn.`
  prefix.
- Never `XLOOKUP`, `XMATCH`, `SORT`, `FILTER`, `UNIQUE`, `SEQUENCE`. Do that work
  in Python.
- Quote sheet names with spaces (`='My Sheet'!B5`).

## openpyxl gotchas

- `data_only=True` gives values without formulas. Saving it destroys every
  formula. On a fresh openpyxl file it returns `None` until recalculated.
- Merged cells take writes on the top-left cell only.
- `.xlsm` needs `keep_vba=True`. Mixed bold or italic text needs
  `rich_text=True`.
- Saving drops text boxes, shapes and slicers. Check `xl/drawings/` for
  `<xdr:sp ` and `xl/slicers/` first and warn the user.
- Malformed number formats, defined names starting with `=` and duplicate table
  headers are saved as written and trigger repair.
- Every new formula needs its own `number_format`.
- On new charts set `roundedCorners = False`, `overlay = False` on legend and
  titles, and `x_axis.delete = False`, `y_axis.delete = False` when it has axes.
  With a `DateAxis`, set `y_axis.crossAx = 500`.

## Financial models

Unless the user or file says otherwise.

- Colours are blue (`0000FF`) for inputs, black for formulas, green (`008000`)
  for cross-sheet links, red (`FF0000`) for external links, yellow fill for key
  assumptions.
- Currency `$#,##0` with the unit in the header, zeros as `-`, negatives in
  parentheses (`$#,##0;($#,##0);-`). Percentages `0.0%` stored as fractions.
  Multiples `0.0x`. Years as text.
- Each assumption in its own cell, referenced (`=B5*(1+$B$6)`). Same formula
  across every period. Guard zero denominators.
