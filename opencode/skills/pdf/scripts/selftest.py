#!/usr/bin/env python3
"""Self-test for check_bounding_boxes.py."""

from check_bounding_boxes import check


def field(label, entry, font_size=10):
    return {
        "page_number": 1,
        "description": "field",
        "label_bounding_box": label,
        "entry_bounding_box": entry,
        "entry_text": {"text": "x", "font_size": font_size},
    }


messages, failed = check({"form_fields": [field([10, 10, 40, 20], [50, 10, 100, 25])]})
assert not failed, messages

messages, failed = check(
    {"form_fields": [field([10, 10, 40, 20], [30, 10, 100, 25])]}
)
assert failed and any("intersection" in message for message in messages)

messages, failed = check({"form_fields": [field([10, 10, 40, 20], [50, 10, 100, 17])]})
assert failed and any("too short" in message for message in messages)

print("ok")
