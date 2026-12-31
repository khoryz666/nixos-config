"""Fill a PDF's own form fields from a values.json list.

Usage: python fill_fillable_fields.py input.pdf values.json output.pdf
"""

import json
import sys

from pypdf import PdfReader, PdfWriter

from extract_form_field_info import get_field_info


def patch_choice_options():
    from pypdf.constants import FieldDictionaryAttributes
    from pypdf.generic import DictionaryObject

    original = DictionaryObject.get_inherited

    def patched(self, key, default=None):
        value = original(self, key, default)
        if key == FieldDictionaryAttributes.Opt and isinstance(value, list):
            if all(isinstance(item, list) and len(item) == 2 for item in value):
                return [item[0] for item in value]
        return value

    DictionaryObject.get_inherited = patched


def validate_choice(info, value):
    if info["type"] == "checkbox":
        allowed = {v for v in (info.get("checked_value"), info.get("unchecked_value")) if v is not None}
        if not allowed:
            allowed = {"/Yes", "/On", "/Off"}
        if value not in allowed:
            return (
                f'ERROR: Invalid value "{value}" for checkbox field "{info["field_id"]}". '
                f"Valid values are: {sorted(allowed)}"
            )
    elif info["type"] == "radio_group":
        allowed = [option["value"] for option in info.get("radio_options", [])]
        if value not in allowed:
            return (
                f'ERROR: Invalid value "{value}" for radio group field "{info["field_id"]}". '
                f"Valid values are: {allowed}"
            )
    elif info["type"] == "choice":
        allowed = [option["value"] for option in info.get("choice_options", [])]
        if value not in allowed:
            return (
                f'ERROR: Invalid value "{value}" for choice field "{info["field_id"]}". '
                f"Valid values are: {allowed}"
            )
    return None


def fill(input_pdf, values_json, output_pdf):
    with open(values_json) as handle:
        values = json.load(handle)

    reader = PdfReader(input_pdf)
    info = {entry["field_id"]: entry for entry in get_field_info(reader)}

    failed = False
    by_page = {}
    for field in values:
        field_id = field["field_id"]
        known = info.get(field_id)
        if known is None:
            failed = True
            print(f"ERROR: `{field_id}` is not a valid field ID")
            continue
        if field["page"] != known.get("page"):
            failed = True
            print(
                f"ERROR: Incorrect page number for `{field_id}` "
                f"(got {field['page']}, expected {known.get('page')})"
            )
            continue
        if "value" in field:
            error = validate_choice(known, field["value"])
            if error:
                failed = True
                print(error)
                continue
            by_page.setdefault(field["page"], {})[field_id] = field["value"]

    if failed:
        sys.exit(1)

    writer = PdfWriter(clone_from=reader)
    for page_number, page_values in by_page.items():
        writer.update_page_form_field_values(
            writer.pages[page_number - 1], page_values, auto_regenerate=False
        )
    writer.set_need_appearances_writer(True)
    with open(output_pdf, "wb") as handle:
        writer.write(handle)
    print(f"Filled {sum(len(v) for v in by_page.values())} fields into {output_pdf}")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        print("Usage: fill_fillable_fields.py <input pdf> <field_values.json> <output pdf>")
        sys.exit(1)
    patch_choice_options()
    fill(sys.argv[1], sys.argv[2], sys.argv[3])
