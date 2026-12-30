"""Check a fields.json for overlapping or too-small form text boxes.

Usage: python check_bounding_boxes.py fields.json
"""

import json
import sys


def intersects(a, b):
    return not (a[0] >= b[2] or a[2] <= b[0] or a[1] >= b[3] or a[3] <= b[1])


def check(fields):
    messages = [f"Read {len(fields['form_fields'])} fields"]
    pages = {p["page_number"]: p for p in fields.get("pages", [])}
    boxes = []
    for field in fields["form_fields"]:
        boxes.append(("label", field["label_bounding_box"], field))
        boxes.append(("entry", field["entry_bounding_box"], field))

    failed = False
    for index, (kind, rect, field) in enumerate(boxes):
        if rect[2] <= rect[0] or rect[3] <= rect[1]:
            failed = True
            messages.append(
                f"FAILURE: invalid/inverted {kind} bounding box for "
                f"`{field['description']}` ({rect})"
            )
            if len(messages) >= 20:
                messages.append("Aborting further checks; fix bounding boxes and try again")
                return messages, True
        for other_kind, other_rect, other_field in boxes[index + 1 :]:
            if field["page_number"] != other_field["page_number"]:
                continue
            if intersects(rect, other_rect):
                failed = True
                messages.append(
                    f"FAILURE: intersection between {kind} bounding box for "
                    f"`{field['description']}` ({rect}) and {other_kind} bounding box "
                    f"for `{other_field['description']}` ({other_rect})"
                )
                if len(messages) >= 20:
                    messages.append("Aborting further checks; fix bounding boxes and try again")
                    return messages, True
        if kind == "entry" and "entry_text" in field:
            entry_text = field["entry_text"]
            explicit_size = "font_size" in entry_text
            text_val = str(entry_text.get("text", "")).strip()
            if not explicit_size and len(text_val) <= 1:
                continue  # single-character checkbox mark without explicit font_size
            font_size = entry_text.get("font_size", 14)
            height = rect[3] - rect[1]
            page_info = pages.get(field["page_number"], {})
            if "image_height" in page_info and ("pdf_height" in page_info or "height" in page_info):
                pdf_h = page_info.get("pdf_height", page_info.get("height"))
                height = height * (pdf_h / page_info["image_height"])
            elif "image_height" in page_info and "pdf_height" not in page_info:
                # Image-pixel coordinates without pdf_height: assume standard 792 pt page height
                height = height * (792.0 / page_info["image_height"])
            if height < font_size:
                failed = True
                messages.append(
                    f"FAILURE: entry bounding box height ({height:.1f}) for "
                    f"`{field['description']}` is too short for the text content "
                    f"(font size: {font_size}). Increase the box height or decrease the font size."
                )
                if len(messages) >= 20:
                    messages.append("Aborting further checks; fix bounding boxes and try again")
                    return messages, True

    if not failed:
        messages.append("SUCCESS: All bounding boxes are valid")
    return messages, failed


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: check_bounding_boxes.py <fields.json>")
        sys.exit(1)
    with open(sys.argv[1]) as handle:
        messages, failed = check(json.load(handle))
    for message in messages:
        print(message)
    sys.exit(1 if failed else 0)
