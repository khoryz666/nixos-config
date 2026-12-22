# Filling PDF forms

Follow the steps in order. Run scripts from this file's directory.

```
check_fillable_fields.py
  ├─ fillable ──▶ field_info.json ──▶ values.json ──▶ fill_fillable_fields.py
  └─ not ───────▶ extract_form_structure.py ──▶ A, hybrid or B
                    ──▶ fields.json ──▶ check_bounding_boxes.py
                    ──▶ fill_pdf_form_with_annotations.py
                    ──▶ convert_pdf_to_images.py, view
```

## Fillable fields

1. `python scripts/extract_form_field_info.py in.pdf field_info.json` lists
   fields. Each has `field_id`, `page` (1-based), `rect` ([left, bottom, right,
   top], y=0 at the bottom) and `type`.
   - `text`
   - `checkbox` with `checked_value` and `unchecked_value`
   - `radio_group` with `radio_options` of `{value, rect}`
   - `choice` with `choice_options` of `{value, text}`
2. `python scripts/convert_pdf_to_images.py in.pdf images/` and view the pages
   to learn what each field is for.
3. Write `values.json`. `field_id` and `page` must match `field_info.json`. A
   checkbox takes its `checked_value`, a radio group one of its option values.

   ```json
   [
     {"field_id": "last_name", "description": "Last name", "page": 1, "value": "Simpson"},
     {"field_id": "Checkbox12", "description": "18 or over", "page": 1, "value": "/On"}
   ]
   ```

4. `python scripts/fill_fillable_fields.py in.pdf values.json out.pdf`. It
   validates ids and values. Fix what it reports and rerun.

## Non-fillable fields

Text is added as annotations. Run
`python scripts/extract_form_structure.py in.pdf form_structure.json`. It gives
`labels` (text with `x0`, `top`, `x1`, `bottom` in PDF points), `lines`,
`checkboxes` (squares only) and `row_boundaries`. Here y=0 is the top of the
page.

| Structure result | Approach |
|---|---|
| Meaningful labels | A, structure coordinates |
| Labels but fields missing (round checkboxes, faint or unusual controls) | Hybrid |
| Few or no labels, or `(cid:X)` text | B, visual estimation |

### A, structure coordinates

- Join adjacent labels (`Last` + `Name`). Similar `top` means same row.
- Text entry runs from `label.x1 + 5` to the next label's `x0` or the row edge,
  from the label's `top` to the row line below.
- Checkbox entry is the checkbox rectangle as given.
- `pages` carries `pdf_width` and `pdf_height`, which marks PDF coordinates.

```json
{
  "pages": [{"page_number": 1, "pdf_width": 612, "pdf_height": 792}],
  "form_fields": [
    {"page_number": 1, "description": "Last name entry", "field_label": "Last Name",
     "label_bounding_box": [43, 63, 87, 73], "entry_bounding_box": [92, 63, 260, 79],
     "entry_text": {"text": "Smith", "font_size": 10}},
    {"page_number": 1, "description": "US citizen Yes", "field_label": "Yes",
     "label_bounding_box": [260, 200, 280, 210], "entry_bounding_box": [285, 197, 292, 205],
     "entry_text": {"text": "X"}}
  ]
}
```

### B, visual estimation

1. `python scripts/convert_pdf_to_images.py in.pdf images/`.
2. Note rough pixel positions of labels, entry areas and checkboxes.
3. Refine each field from a zoomed crop (about 50 px padding, group nearby
   fields). Use `convert` if `magick` is missing.

   ```bash
   magick images/page_1.png -crop 300x80+50+120 +repage crops/name.png
   ```

   Full coordinates are crop coordinates plus the crop offset. An entry at
   (52, 18) in a crop starting at (50, 120) is at (102, 138).
4. `pages` carries `image_width` and `image_height`, which marks image
   coordinates. Fields take the same shape as in A.

### Hybrid

Use A for detected fields and B for the rest. Convert B's pixels to PDF
coordinates so the file uses one system.

```
pdf_x = image_x * pdf_width / image_width
pdf_y = image_y * pdf_height / image_height
```

### Validate, fill, verify

```bash
python scripts/check_bounding_boxes.py fields.json   # overlaps, boxes too small for the font
python scripts/fill_pdf_form_with_annotations.py in.pdf fields.json out.pdf
python scripts/convert_pdf_to_images.py out.pdf verify/
```

Fix every bounding-box error before filling. If text lands wrong, check that A
uses PDF coordinates with `pdf_width`, B uses accurate pixels with matching
image size, and hybrid conversions are right.
