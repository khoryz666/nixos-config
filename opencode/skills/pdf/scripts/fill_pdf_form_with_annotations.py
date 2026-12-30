"""Write fields.json entries as text annotations onto a non-fillable PDF.

Usage: python fill_pdf_form_with_annotations.py input.pdf fields.json output.pdf
"""

import json
import sys

from pypdf import PdfReader, PdfWriter
from pypdf.annotations import FreeText


def from_image(box, image_width, image_height, origin_x, origin_y, pdf_width, pdf_height):
    x_scale = pdf_width / image_width
    y_scale = pdf_height / image_height
    left = origin_x + box[0] * x_scale
    right = origin_x + box[2] * x_scale
    top = origin_y + pdf_height - box[1] * y_scale
    bottom = origin_y + pdf_height - box[3] * y_scale
    return left, bottom, right, top


def from_pdf(box, origin_x, origin_y, pdf_height):
    left, top, right, bottom = box
    return origin_x + left, origin_y + pdf_height - bottom, origin_x + right, origin_y + pdf_height - top


def fill(input_pdf, fields_json, output_pdf):
    with open(fields_json) as handle:
        data = json.load(handle)

    reader = PdfReader(input_pdf)
    writer = PdfWriter()
    writer.append(reader)

    sizes = {
        number: (
            float(page.mediabox.left),
            float(page.mediabox.bottom),
            float(page.mediabox.width),
            float(page.mediabox.height),
        )
        for number, page in enumerate(reader.pages, 1)
    }
    pages = {page["page_number"]: page for page in data.get("pages", [])}

    added = 0
    for field in data["form_fields"]:
        page_number = field["page_number"]
        if page_number not in sizes:
            sys.exit(f"ERROR: page_number {page_number} is out of range for {input_pdf}")
        if page_number not in pages:
            sys.exit(f"ERROR: page_number {page_number} is missing from pages list in {fields_json}")
        page_info = pages[page_number]
        origin_x, origin_y, pdf_width, pdf_height = sizes[page_number]
        if "pdf_width" in page_info or ("width" in page_info and "image_width" not in page_info):
            rect = from_pdf(field["entry_bounding_box"], origin_x, origin_y, pdf_height)
        elif "image_width" in page_info and "image_height" in page_info:
            rect = from_image(
                field["entry_bounding_box"],
                page_info["image_width"],
                page_info["image_height"],
                origin_x,
                origin_y,
                pdf_width,
                pdf_height,
            )
        else:
            sys.exit(f"ERROR: page {page_number} needs pdf_width/pdf_height or image_width/image_height")

        entry = field.get("entry_text", {})
        text = entry.get("text", "")
        if not text:
            continue
        writer.add_annotation(
            page_number=page_number - 1,
            annotation=FreeText(
                text=text,
                rect=rect,
                font=entry.get("font", "Arial"),
                font_size=f"{entry.get('font_size', 14)}pt",
                font_color=entry.get("font_color", "000000"),
                border_color=None,
                background_color=None,
            ),
        )
        added += 1

    with open(output_pdf, "wb") as handle:
        writer.write(handle)
    print(f"Successfully filled PDF form and saved to {output_pdf}")
    print(f"Added {added} text annotations")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        print("Usage: fill_pdf_form_with_annotations.py <input pdf> <fields.json> <output pdf>")
        sys.exit(1)
    fill(sys.argv[1], sys.argv[2], sys.argv[3])
