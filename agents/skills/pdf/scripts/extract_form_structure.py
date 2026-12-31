"""Find labels, lines, checkboxes and row boundaries in a non-fillable PDF.

Coordinates use the top of the page as y=0.

Usage: python extract_form_structure.py input.pdf form_structure.json
"""

import json
import sys

import pdfplumber


def extract(pdf_path):
    result = {
        "pages": [],
        "labels": [],
        "lines": [],
        "checkboxes": [],
        "row_boundaries": [],
    }
    with pdfplumber.open(pdf_path) as pdf:
        for page_number, page in enumerate(pdf.pages, 1):
            result["pages"].append(
                {
                    "page_number": page_number,
                    "pdf_width": float(page.width),
                    "pdf_height": float(page.height),
                    "width": float(page.width),
                    "height": float(page.height),
                }
            )
            for word in page.extract_words():
                result["labels"].append(
                    {
                        "page": page_number,
                        "text": word["text"],
                        "x0": round(float(word["x0"]), 1),
                        "top": round(float(word["top"]), 1),
                        "x1": round(float(word["x1"]), 1),
                        "bottom": round(float(word["bottom"]), 1),
                    }
                )
            for line in page.lines:
                x0, x1 = float(line["x0"]), float(line["x1"])
                if abs(x1 - x0) > float(page.width) * 0.5 and abs(float(line["top"]) - float(line["bottom"])) <= 2.0:
                    result["lines"].append(
                        {
                            "page": page_number,
                            "y": round(float(line["top"]), 1),
                            "x0": round(x0, 1),
                            "x1": round(x1, 1),
                        }
                    )
            for rect in page.rects:
                x0, x1 = float(rect["x0"]), float(rect["x1"])
                top, bottom = float(rect["top"]), float(rect["bottom"])
                width, height = x1 - x0, bottom - top
                if 5 <= width <= 15 and 5 <= height <= 15 and abs(width - height) < 2:
                    result["checkboxes"].append(
                        {
                            "page": page_number,
                            "x0": round(x0, 1),
                            "top": round(top, 1),
                            "x1": round(x1, 1),
                            "bottom": round(bottom, 1),
                            "center_x": round((x0 + x1) / 2, 1),
                            "center_y": round((top + bottom) / 2, 1),
                        }
                    )

    by_page = {}
    for line in result["lines"]:
        by_page.setdefault(line["page"], set()).add(line["y"])
    for page, ys in by_page.items():
        ys = sorted(ys)
        for top, bottom in zip(ys, ys[1:]):
            result["row_boundaries"].append(
                {
                    "page": page,
                    "row_top": top,
                    "row_bottom": bottom,
                    "row_height": round(bottom - top, 1),
                }
            )
    return result


def main():
    if len(sys.argv) != 3:
        print("Usage: extract_form_structure.py <input.pdf> <output.json>")
        sys.exit(1)
    print(f"Extracting structure from {sys.argv[1]}...")
    result = extract(sys.argv[1])
    with open(sys.argv[2], "w") as handle:
        json.dump(result, handle, indent=2)
    print("Found:")
    print(f"  - {len(result['pages'])} pages")
    print(f"  - {len(result['labels'])} text labels")
    print(f"  - {len(result['lines'])} horizontal lines")
    print(f"  - {len(result['checkboxes'])} checkboxes")
    print(f"  - {len(result['row_boundaries'])} row boundaries")
    print(f"Saved to {sys.argv[2]}")


if __name__ == "__main__":
    main()
