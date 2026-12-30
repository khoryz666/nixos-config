#!/usr/bin/env python3
"""Repair the mechanical slips that make draw.io reject a .drawio file.

Strips text around the diagram, escapes unescaped < and & in attribute values,
and fixes a default layer written as its own parent.
"""

import os
import re
import sys
import tempfile
from pathlib import Path

DIAGRAM_RE = re.compile(r"<mxfile[\s\S]*?</mxfile>|<mxGraphModel[\s\S]*?</mxGraphModel>")
ATTR_RE = re.compile(r'="([^"]*)"')
BAD_AMP_RE = re.compile(r"&(?!(?:amp|lt|gt|quot|apos|#[0-9]+|#x[0-9a-fA-F]+);)")
MXCELL_TAG_RE = re.compile(r"<mxCell\b([^>]*?)(/?)>")


def _fix_self_parent(match: re.Match) -> str:
    attrs, slash = match.group(1), match.group(2)
    id_m = re.search(r'\bid="([^"]+)"', attrs)
    parent_m = re.search(r'\s*\bparent="([^"]+)"', attrs)
    if not id_m or not parent_m or id_m.group(1) != parent_m.group(1):
        return match.group(0)
    if id_m.group(1) == "0":
        new_attrs = attrs[:parent_m.start()] + attrs[parent_m.end():]
    else:
        new_attrs = attrs[:parent_m.start()] + ' parent="0"' + attrs[parent_m.end():]
    return f"<mxCell{new_attrs}{slash}>"


def repair(xml: str) -> str:
    match = DIAGRAM_RE.search(xml)
    if match and xml.strip() != match.group(0):
        xml = match.group(0)

    def escape(match: re.Match) -> str:
        value = match.group(1).replace("<", "&lt;")
        value = BAD_AMP_RE.sub("&amp;", value)
        return f'="{value}"'

    xml = ATTR_RE.sub(escape, xml)
    return MXCELL_TAG_RE.sub(_fix_self_parent, xml)


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit("usage: repair_drawio.py FILE.drawio")
    path = Path(sys.argv[1])
    try:
        xml = path.read_text(encoding="utf-8")
        fixed = repair(xml)
        fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=path.parent)
        os.close(fd)
        tmp = Path(tmp_name)
        try:
            tmp.write_text(fixed, encoding="utf-8")
            tmp.replace(path)
        except BaseException:
            tmp.unlink(missing_ok=True)
            raise
    except OSError as error:
        sys.exit(f"repair_drawio: {error}")


if __name__ == "__main__":
    main()
