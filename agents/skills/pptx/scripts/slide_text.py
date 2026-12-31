"""Print each PowerPoint slide as markdown under `<!-- Slide number: N -->`.

Usage: python slide_text.py deck.pptx
"""

import os
import re
import sys
import zipfile

from pptx.package import Package


def one_line(text):
    return " ".join(str(text).split())


def position(shape):
    try:
        return (shape.top or 0, shape.left or 0)
    except Exception:
        return (0, 0)


def table_lines(rows):
    lines = [
        "| " + " | ".join(one_line(cell).replace("|", "\\|") for cell in row) + " |"
        for row in rows
    ]
    if lines:
        lines.insert(1, "|" + " --- |" * len(rows[0]))
    return lines


def chart_lines(chart):
    heading = "### Chart"
    try:
        if chart.has_title and chart.chart_title.has_text_frame:
            heading += ": " + one_line(chart.chart_title.text_frame.text)
        categories = [category.label for category in chart.plots[0].categories]
        series = [(item.name, list(item.values)) for item in chart.series]
    except Exception as error:
        return [
            heading,
            f"[chart data not readable ({type(error).__name__}): render the slide to see it]",
        ]
    rows = [["Category", *(name for name, _ in series)]]
    for index, category in enumerate(categories):
        rows.append(
            [category, *(values[index] if index < len(values) else "" for _, values in series)]
        )
    return [heading, "", *table_lines(rows)]


def picture_alt(shape):
    for element in shape._element.iter():
        if element.tag.endswith("}cNvPr"):
            return one_line(element.get("descr", ""))
    return ""


def shape_lines(shape):
    tag = shape._element.tag
    if tag.endswith("}grpSp"):
        return group_lines(shape.shapes)
    if tag.endswith("}pic"):
        return [f"![{picture_alt(shape)}]({shape.name})"]
    if getattr(shape, "has_table", False):
        rows = [[cell.text for cell in row.cells] for row in shape.table.rows]
        return ["", *table_lines(rows), ""]
    if getattr(shape, "has_chart", False):
        return ["", *chart_lines(shape.chart), ""]
    if shape.has_text_frame and shape.text_frame.text.strip():
        text = shape.text_frame.text.replace("\v", "\n")
        is_title = shape.is_placeholder and shape.placeholder_format.idx == 0
        return ["# " + text.lstrip() if is_title else text]
    return []


def group_lines(shapes):
    lines = []
    try:
        members = list(shapes)
    except Exception:
        members = []
        for index in range(len(shapes)):
            try:
                members.append(shapes[index])
            except Exception as error:
                members.append(error)
    for shape in sorted(members, key=lambda item: position(item) if not isinstance(item, Exception) else (0, 0)):
        try:
            if isinstance(shape, Exception):
                raise shape
            lines += shape_lines(shape)
        except Exception as error:
            lines.append(
                f"[shape not readable ({type(error).__name__}): render the slide to see it]"
            )
    return lines


def slide_markdown(slide, number):
    lines = [f"<!-- Slide number: {number} -->", *group_lines(slide.shapes)]
    try:
        notes = slide.notes_slide.notes_text_frame if slide.has_notes_slide else None
        if notes is not None and notes.text.strip():
            lines += ["", "### Notes:", notes.text.replace("\v", "\n")]
    except Exception as error:
        lines += ["", f"[notes not readable ({type(error).__name__})]"]
    return re.sub(r"\n{3,}", "\n\n", "\n".join(lines).strip())


def main():
    if len(sys.argv) != 2:
        sys.exit("Usage: python slide_text.py deck.pptx")
    path = sys.argv[1]
    if not os.path.isfile(path):
        sys.exit(f"Error: {path} {'is not a file' if os.path.exists(path) else 'does not exist'}")
    if not zipfile.is_zipfile(path):
        sys.exit(f"Error: {path} is corrupt, password-protected, or an old .ppt (not a zip archive)")
    try:
        deck = getattr(Package.open(path).main_document_part, "presentation", None)
    except Exception as error:
        sys.exit(f"Error: cannot read {path}: {error}")
    if deck is None:
        sys.exit(f"Error: {path} is not a .pptx, .pptm, .potx or .ppsx file")
    sys.stdout.reconfigure(errors="replace")
    try:
        blocks = [slide_markdown(slide, number) for number, slide in enumerate(deck.slides, 1)]
        print("\n\n".join(blocks) or "[no slides; layouts and masters are not printed]", flush=True)
    except BrokenPipeError:
        os.dup2(os.open(os.devnull, os.O_WRONLY), sys.stdout.fileno())


if __name__ == "__main__":
    main()
