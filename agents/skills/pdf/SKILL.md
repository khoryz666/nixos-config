---
name: pdf
description: Use for anything with PDF files, such as reading or extracting text and tables, merging, splitting, rotating, watermarking, creating, filling forms, encrypting or decrypting, extracting images, or OCR on scans.
---

# pdf

To fill a form, read `FORMS.md` in this skill's directory and follow it in
order. New PDFs follow the `write` skill for words and look, plain black on
white, and stay outside Open Artifacts.

| Task | Tool |
|---|---|
| Read, merge, split, rotate, encrypt, watermark | `pypdf` |
| Text and tables | `pdfplumber` (`extract_text`, `extract_tables`) |
| Create | `reportlab` (Platypus for multi-page) |
| CLI text | `pdftotext [-layout] [-f 1 -l 5] in.pdf out.txt` |
| CLI merge, split, rotate, decrypt | `qpdf` |
| Images | `pdfimages -j in.pdf prefix` |
| OCR | `pdf2image` then `pytesseract` |

## pypdf

```python
from pypdf import PdfReader, PdfWriter
r = PdfReader("in.pdf"); w = PdfWriter()
for p in r.pages:
    p.rotate(90)                     # optional
    p.merge_page(PdfReader("wm.pdf").pages[0])   # optional watermark
    w.add_page(p)
w.encrypt("user", "owner")           # optional
w.write("out.pdf")
```

Merge by adding pages from several readers. Split by one writer per page.
Metadata is `r.metadata.title`, `.author`, etc.

## qpdf

```bash
qpdf --empty --pages a.pdf b.pdf -- merged.pdf
qpdf in.pdf --pages . 1-5 -- part.pdf
qpdf in.pdf out.pdf --rotate=+90:1
qpdf --password=PW --decrypt in.pdf out.pdf
```

## Gotchas

- Never Unicode sub or superscripts (₂, ²). Built-in fonts render them as black
  boxes. Use `<sub>` and `<super>` in `Paragraph`.
- Tables in `pdfplumber` come back as row lists. Feed them to
  `pd.DataFrame(t[1:], columns=t[0])` for export.
