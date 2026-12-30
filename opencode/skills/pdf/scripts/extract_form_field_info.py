"""List PDF form fields with their page, rectangle and type.

Usage: python extract_form_field_info.py input.pdf field_info.json
"""

import json
import sys

from pypdf import PdfReader


def full_field_id(annotation):
    parts = []
    node = annotation
    while node:
        name = node.get("/T")
        if name:
            parts.append(str(name))
        node = node.get("/Parent")
    return ".".join(reversed(parts)) if parts else None


def rect_values(rect):
    return [float(v) for v in rect] if rect is not None else None


def make_field(field_id, field):
    out = {"field_id": field_id}
    kind = field.get("/FT")
    if kind == "/Tx":
        out["type"] = "text"
    elif kind == "/Btn":
        out["type"] = "checkbox"
        states = list(field.get("/_States_", []) or [])
        if states:
            off = "/Off" if "/Off" in states else states[0]
            on = next((state for state in states if state != "/Off"), states[-1])
            out["checked_value"] = on
            out["unchecked_value"] = off
    elif kind == "/Ch":
        out["type"] = "choice"
        options = []
        for state in field.get("/_States_", []) or []:
            if isinstance(state, list):
                value = str(state[0]) if state else ""
                text = str(state[1]) if len(state) > 1 else value
            else:
                value = text = str(state)
            options.append({"value": value, "text": text})
        out["choice_options"] = options
    else:
        out["type"] = f"unknown ({kind})"
    return out


def get_field_info(reader):
    by_id = {}
    radio_names = set()

    for field_id, field in (reader.get_fields() or {}).items():
        if field.get("/Kids"):
            if field.get("/FT") == "/Btn":
                flags = int(field.get("/Ff", 0) or 0)
                if flags & (1 << 15):  # Radio bit in PDF spec
                    radio_names.add(field_id)
                    continue
            if field.get("/FT") is None:
                continue  # non-terminal container node
        by_id[field_id] = make_field(field_id, field)

    radios = {}
    for page_number, page in enumerate(reader.pages, 1):
        annotations = page.get("/Annots", []) or []
        for raw in annotations:
            annotation = raw.get_object() if hasattr(raw, "get_object") else raw
            field_id = full_field_id(annotation)
            if field_id in by_id:
                by_id[field_id]["page"] = page_number
                by_id[field_id]["rect"] = rect_values(annotation.get("/Rect"))
            elif field_id in radio_names:
                try:
                    states = annotation["/AP"]["/N"]
                    on_values = [str(key) for key in states.keys() if str(key) != "/Off"]
                except (KeyError, TypeError):
                    continue
                if len(on_values) != 1:
                    continue
                group = radios.setdefault(
                    field_id,
                    {
                        "field_id": field_id,
                        "type": "radio_group",
                        "page": page_number,
                        "radio_options": [],
                    },
                )
                group["radio_options"].append(
                    {"value": on_values[0], "rect": rect_values(annotation.get("/Rect"))}
                )

    located = [entry for entry in by_id.values() if "page" in entry]
    for entry in by_id.values():
        if "page" not in entry:
            print(f"Unable to determine location for field id: {entry.get('field_id')}, ignoring")

    fields = located + list(radios.values())

    def sort_key(field):
        if "radio_options" in field:
            options = field["radio_options"]
            rect = (options[0].get("rect") if options else None) or [0, 0, 0, 0]
        else:
            rect = field.get("rect") or [0, 0, 0, 0]
        return (field.get("page", 0), -rect[1], rect[0])

    fields.sort(key=sort_key)
    return fields


def main():
    if len(sys.argv) != 3:
        print("Usage: extract_form_field_info.py <input pdf> <output json>")
        sys.exit(1)

    fields = get_field_info(PdfReader(sys.argv[1]))
    with open(sys.argv[2], "w") as handle:
        json.dump(fields, handle, indent=2)
    print(f"Wrote {len(fields)} fields to {sys.argv[2]}")


if __name__ == "__main__":
    main()
