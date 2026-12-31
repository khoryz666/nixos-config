"""Paragraphs of a Markdown, text or ODT document, each with a location to cite."""

from __future__ import annotations

import re
import zipfile
from pathlib import Path

from defusedxml import ElementTree as ET

OFFICE_NS = "urn:oasis:names:tc:opendocument:xmlns:office:1.0"
TEXT_NS = "urn:oasis:names:tc:opendocument:xmlns:text:1.0"
TABLE_NS = "urn:oasis:names:tc:opendocument:xmlns:table:1.0"
REFERENCE = re.compile(r"^\[\d+\]|\bpp?\.\s*\d|\bAccessed:|\bdoi:")
CODE = re.compile(r"(?:^|\s)(?:def |class |function |import |const |let |var )|::|=>|;\S")
BLOCK_START = re.compile(r"^(?:#{1,6}\s|[-*+]\s|\d+[.)]\s|>\s|\||\[\d+\]\s)")


def _odt_text(elem: ET.Element) -> str:
    parts: list[str] = []
    if elem.text:
        parts.append(elem.text)
    for child in elem:
        tag = child.tag
        if tag in (f"{{{TABLE_NS}}}table", f"{{{TEXT_NS}}}note", f"{{{OFFICE_NS}}}annotation"):
            pass
        elif tag == f"{{{TEXT_NS}}}s":
            c = child.get(f"{{{TEXT_NS}}}c")
            parts.append(" " * (int(c) if c and c.isdigit() else 1))
        elif tag in (f"{{{TEXT_NS}}}tab", f"{{{TEXT_NS}}}line-break"):
            parts.append(" ")
        else:
            parts.append(_odt_text(child))
        if child.tail:
            parts.append(child.tail)
    return "".join(parts)


def _walk_odt(elem: ET.Element, out: list[str]) -> None:
    tag = elem.tag
    if tag in (f"{{{TABLE_NS}}}table", f"{{{TEXT_NS}}}note", f"{{{OFFICE_NS}}}annotation"):
        return
    if tag in (f"{{{TEXT_NS}}}p", f"{{{TEXT_NS}}}h"):
        text = " ".join(_odt_text(elem).split())
        out.append(text)
        return
    for child in elem:
        _walk_odt(child, out)


def _md_paragraphs(path: Path) -> list[tuple[str, str]]:
    out: list[tuple[str, str]] = []
    in_fence = False
    buf_loc = ""
    buf_parts: list[str] = []

    def flush() -> None:
        nonlocal buf_loc, buf_parts
        if buf_parts:
            out.append((buf_loc, " ".join(buf_parts)))
            buf_loc = ""
            buf_parts = []

    for n, raw in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
        line = raw.strip()
        if line.startswith(("```", "~~~")):
            flush()
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        if not line:
            flush()
            continue
        if BLOCK_START.match(line):
            flush()
            out.append((f"{path}:{n}", line))
            continue
        if not buf_parts:
            buf_loc = f"{path}:{n}"
            buf_parts.append(line)
        else:
            buf_parts.append(line)
        if line[-1] in ".!?":
            flush()
    flush()
    return out


def paragraphs(path: Path) -> list[tuple[str, str]]:
    """[(location, text)]: `file:line` for text files, `file#pN` (Nth paragraph) for .odt."""
    if path.suffix.lower() == ".odt":
        with zipfile.ZipFile(path) as z:
            xml = z.read("content.xml")
        root = ET.fromstring(xml)
        raw_paras: list[str] = []
        _walk_odt(root, raw_paras)
        out = [(f"{path}#p{n}", text) for n, text in enumerate(raw_paras, 1)]
        out = [(loc, text) for loc, text in out if not REFERENCE.search(text)]
    else:
        out = _md_paragraphs(path)
    return [(loc, text) for loc, text in out if text and not CODE.search(text)]
