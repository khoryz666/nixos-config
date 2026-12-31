---
name: pptx
description: "Use when editing, reading or templating an existing .pptx or .potx file, or when the user explicitly asks for a raw scripted .pptx file. New designed presentations and slide decks use Open Artifacts slides with the ui skill and export to .pptx from there."
---

# pptx

Words follow the `write` skill. Paths are relative to this skill's directory.

| Task | Approach |
|---|---|
| Create a designed deck | Open Artifacts `slides` with the `ui` skill, then export `.pptx` |
| Create a raw or plain `.pptx` file | `pptxgenjs` script, built as a structured deck |
| Edit or fill a template | unpack, edit `ppt/slides/slideN.xml`, zip |
| Read | `python scripts/slide_text.py deck.pptx` |

| Script | Does |
|---|---|
| `slide_text.py deck.pptx` | Titles, text, tables, chart data, alt text and notes as markdown. Reads `.potx` |
| `thumbnail.py deck.pptx PREFIX` | Labelled grid of slides for picking layouts. `.pptx` only. Always pass PREFIX or decks overwrite each other's grids |
| `add_slide.py unpacked/ slide2.xml [--after slideN.xml]` | Duplicate a slide or layout with all bookkeeping. On a `.pptx`, pass `-o` or it rewrites the input |
| `clean.py unpacked/` | Drop unreferenced slides, media and rels. Run after `<p:sldIdLst>` is final |
| `apply_theme.js` | `await applyTheme("deck.pptx", THEME)` after `writeFile()` writes theme colours and name |
| `office/validate.py deck.pptx [--original src.pptx]` | Package structure, rels, content types and slide XML faults. Each failure names its fix |
| `office/soffice.py --headless --convert-to pdf deck.pptx` | LibreOffice wrapper. Bare `soffice` hangs |

## pptxgenjs gotchas

Preinstalled. `npm install pptxgenjs` only if `require` fails.

- Set `pres.layout` before adding slides. `LAYOUT_16x9` is 10 × 5.625 in,
  `LAYOUT_WIDE` is 13.3 × 7.5 in. Off-canvas coordinates are not clamped.
- Hex colours have no `#` and 6 digits. `#FF0000` or 8 digits corrupt the file.
  Use `transparency` (0 to 100) on fills and images, `opacity` (0 to 1) on
  shadows.
- Option objects are mutated in place. Build a fresh one per `add*` call.
- Shadow `offset` must be ≥ 0. For an upward shadow use `angle: 270`.
- `letterSpacing` is ignored. Use `charSpacing`.
- Lists use `bullet: true` per item, never a literal `•`. Set `breakLine: true`
  on all but the last. Space with `paraSpaceAfter`, not `lineSpacing`.
- One `new pptxgen()` per file.
- `rectRadius` works only on `ROUNDED_RECTANGLE`. No gradient fills.
- Every `addText` without a `placeholder` needs `isTextBox: true` for screen
  readers.
- Text boxes are padded. Set `margin: 0` when text aligns with a shape edge.
- Speaker notes go in `slide.addNotes("...")`.
- Keep charts native with `addChart()`. Compute extra series (trendlines, error
  bars) yourself. Only chart types PowerPoint lacks (Sankey, network) go in as
  images.
- Default charts need `showTitle` and `title`, `showValue` with
  `dataLabelPosition`, `chartColors`, quiet gridlines
  (`valGridLine: { color, size }`, `catGridLine: { style: "none" }`) and
  `showLegend: false` for one series.
- Stacked bar or column labels must be `ctr`, `inEnd` or `inBase`. `outEnd`
  corrupts the file.
- A combo series on a secondary axis needs both `valAxes` and `catAxes`, two
  entries each, or PowerPoint discards the chart.
- Never reorder `<p:presentation>` children.
- `defineSlideMaster()` makes a layout, not a master. Call it a layout to the
  user.
- `pres.company` and a layout `title` are written unescaped. Write `&amp;` there
  and in the matching `masterName`.
- After `writeFile()`, run `validate.py` and fix faults in the generator.

## Structured decks

Default for every new deck unless the user wants a throwaway.

1. Theme first. `THEME = { name, headFontFace, bodyFontFace, colors: { dk1, lt1,
   dk2, lt2, accent1..accent6, hlink, folHlink } }`. `pres.theme` takes only the
   two fonts. Chart text is hard-coded Arial, so give its `*FontFace` options
   `"+mn-lt"` (body) or `"+mj-lt"` (heading).
2. `const C = pres.SchemeColor` for every colour (`C.text1` is `dk1`,
   `C.background1` is `lt1`). These options take hex only, read from `THEME`:
   `valGridLine.color`, `catGridLine.color`, `shadow.color`, and on a one-series
   bar chart `invertedColors` or several `chartColors`.
3. `pres.addSection({ title })` before each section's first slide, then
   `sectionTitle` on every `addSlide`, or slides land in a stray section.
4. One layout per frame (title, divider, title only, chart, table). Text regions
   are named placeholders with position, size, weight and `color`. Chart, image
   and table placeholders need `color` too. Footer, logo and `slideNumber` live
   on the layout.
5. Fill by name with `addSlide({ masterName, sectionTitle })` and
   `addText("…", { placeholder: "title" })`, no position or colour. Misspelt
   names fail silently. `addImage({ placeholder })` needs `w` and `h`.
   `addTable({ placeholder })` needs `w`, and when it auto-pages also `x`, `y`,
   `autoPageSlideStartY`, a layout `margin` clearing the footer, and titles via
   `slide.newAutoPagedSlides`.
6. Content is composed on top of the layout in scheme colours, each shape with
   an `objectName`.
7. `await pres.writeFile({ fileName })`, then `await applyTheme(...)`. It throws
   on a scheme colour in a hex-only option.

## Editing decks and templates

```bash
python scripts/thumbnail.py template.pptx template-thumbs   # .potx: copy to .pptx first
python3 -c 'import sys,zipfile; from pathlib import Path; sys.path.insert(0,"scripts"); from office.common import safe_extract; z=zipfile.ZipFile(sys.argv[1]); safe_extract(z, Path("unpacked")); z.close()' deck.pptx
python scripts/add_slide.py unpacked/ slide2.xml --after slide2.xml
# reorder or delete slides in <p:sldIdLst> of ppt/presentation.xml
python scripts/clean.py unpacked/
# edit ppt/slides/slideN.xml
(cd unpacked && rm -f ../out.pptx && zip -XrDy ../out.pptx .)
python scripts/office/validate.py out.pptx --original deck.pptx
```

- Do all add, delete and reorder work before editing content.
- Never copy a slide file by hand (use `add_slide.py`, which updates bookkeeping and notes any shared chart/SmartArt parts).
- `python-pptx` cannot duplicate slides, loses formatting through
  `text_frame.text` (assign `run.text`), and cannot read SVG or EMF.
- Convert `.ppt` first with `soffice.py --convert-to pptx`. `.potx` packs the
  same and keeps its extension.
- Parse XML with `defusedxml.minidom`. `ElementTree` rewrites prefixes and
  corrupts the deck.
- Fewer source items than template slots means deleting the whole group, not
  just its text.
- One `<a:p>` per list item, copying the sibling `<a:pPr>`. Bullets inherit from
  the layout, never a literal `•`. Bold labels with `b="1"`.
- Leading or trailing spaces need `xml:space="preserve"`.
- Deleting an animated shape means deleting the slide's `<p:timing>` too.

## Content

- One message per slide, fragments not sentences. Full prose goes in notes.
- Main message first, then sections, then conclusion and next steps. Short decks
  skip intro and conclusion.
- Live decks take few words and about 1.5 to 2 minutes per slide. Pre-reads
  carry the whole story.
- A process, flow or structure is a box-and-arrow diagram, not bullets.

## Design

New decks that need visual design belong in Open Artifacts `slides` with the
`ui` skill. Direct `pptxgenjs` decks stay plain black and white unless the user
or template says otherwise.

- White background, black text, greys for secondary text, rules and gridlines.
- One accent colour at most, used only where it aids reading, such as the key
  series in a chart or the one number that matters. Chart series beyond one get
  distinguishable greys or the single accent.
- No decoration. No icons for their own sake, accent lines under titles, colour
  bars, edge stripes, gradients, shadows or cream backgrounds.
- A slide with nothing to show visually stays text. Never add filler images.
- Safe fonts render true to width in QA and ship with Office: Arial, Calibri,
  Cambria, Times New Roman, Courier New, Bookman Old Style, Century Schoolbook.
  Other fonts get about 10% slack. Never Aptos.
- Sizes are title 36 to 44 pt bold, header 20 to 24 pt, body 14 to 16 pt,
  captions 10 to 12 pt grey. Never shrink below. Cut words or split instead.
- Margins at least 0.5 in, gaps 0.3 or 0.5 in used consistently.
- Body text left-aligned. Titles without full stops, at the same place on every
  slide of a type. Chart labels look the same on every chart.

## QA

```bash
python scripts/slide_text.py out.pptx | grep -iE "\bx{3,}\b|lorem|ipsum|\bTODO|\[insert|this.*(page|slide).*layout"
python scripts/office/validate.py out.pptx [--original src.pptx]
python scripts/office/soffice.py --headless --convert-to pdf out.pptx
rm -f slide-*.jpg && pdftoppm -jpeg -r 150 out.pdf slide && ls -1 "$PWD"/slide-*.jpg
```

- Read `slide_text.py` output for missing content, typos and order.
- Always pass `--original` for template decks. Structural checks still report
  inherited problems. A pass does not prove PowerPoint will open it cleanly.
- View every image fresh. Look first for overflow and cut-off text, then
  overlaps, gaps under 0.3 in, margins under 0.5 in, misalignment, low
  contrast, words or numbers split across lines, leftover placeholders and
  titles that drift between slides.
- Fix, rerun all four commands, re-check changed slides, stop.

## Dependencies

`pptxgenjs` (npm), `python-pptx`, `Pillow`, `defusedxml`, `lxml`, LibreOffice,
`pdftoppm`.
