#!/usr/bin/env python3
"""Read or change the text of an ODT in place, keeping its styles, fields and citations.

Usage: odt.py text FILE [WORDS]        numbered paragraphs, or only those holding WORDS
       odt.py replace FILE OLD NEW     OLD is visible text that occurs once
       odt.py after FILE ANCHOR NEW    new paragraph after the one holding ANCHOR, in its style
Every change first copies FILE to .backup/ beside it. Text inside citations,
cross-references, notes and other fields is shown but never changed. The table of
contents is skipped, because LibreOffice rebuilds it.
"""

from __future__ import annotations

import html
import os
import re
import shutil
import sys
import tempfile
import zipfile
from datetime import datetime
from pathlib import Path

HIDDEN = {"text:table-of-content", "text:illustration-index", "text:table-index", "text:tracked-changes",
          "office:annotation", "text:sequence-decls"}
FIELDS = {"text:sequence", "text:sequence-ref", "text:bookmark-ref", "text:reference-ref", "text:note",
          "text:bibliography-mark", "text:page-number", "text:page-count", "text:date", "svg:title", "svg:desc"}
MARK = ("text:reference-mark", "text:bookmark")  # Zotero and others wrap a citation in one of these
CITATION = re.compile(r'text:name="(ZOTERO_|Mendeley|JR_cite)')


def read(path: Path) -> str:
    with zipfile.ZipFile(path) as z:
        return z.read("content.xml").decode("utf-8")


def write(path: Path, xml: str) -> Path:
    """Back up path, then replace its content.xml. Entry order and compression stay (mimetype first, stored)."""
    if (path.parent / f".~lock.{path.name}#").exists():
        sys.exit(f"{path.name} is open in LibreOffice. Close it first, or the change is lost at its next save.")
    folder = path.parent / ".backup"
    folder.mkdir(exist_ok=True)
    backup = folder / f"{path.stem}.{datetime.now():%Y%m%d-%H%M%S-%f}{path.suffix}"
    shutil.copy2(path, backup)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".new", dir=path.parent)
    os.close(fd)
    new = Path(tmp_name)
    try:
        with zipfile.ZipFile(backup) as zin, zipfile.ZipFile(new, "w") as zout:
            for info in zin.infolist():
                data = xml.encode("utf-8") if info.filename == "content.xml" else zin.read(info.filename)
                out_info = zipfile.ZipInfo(info.filename, date_time=info.date_time)
                out_info.compress_type = info.compress_type
                out_info.external_attr = info.external_attr
                zout.writestr(out_info, data, compress_type=info.compress_type)
        new.replace(path)
    except BaseException:
        new.unlink(missing_ok=True)
        raise
    return backup


class Text:
    """The visible text, each character tied to the piece of XML it comes from."""

    def __init__(self, xml: str) -> None:
        self.pieces = re.split(r"(<[^>]+>)", xml)  # text at even places, tags at odd ones
        self.chars: list[tuple[str, int, int, bool]] = []  # character, piece, offset, may change
        self.ends: list[int] = []  # piece of each closing paragraph tag, in order of the line breaks
        hidden, fields, marks, body = 0, 0, 0, False
        for i, piece in enumerate(self.pieces):
            if i % 2 == 0:
                if body and not hidden:
                    free = not fields and not marks
                    self.chars += [(c, i, n, free) for n, c in enumerate(html.unescape(piece))]
                continue
            name = re.match(r"</?([\w:-]+)", piece)
            if not name:
                continue
            tag, closing, empty = name[1], piece.startswith("</"), piece.endswith("/>")
            step = 0 if empty else -1 if closing else 1
            if tag == "office:text":
                body = not closing
            hidden += step * (tag in HIDDEN)
            fields += step * (tag in FIELDS)
            if tag.startswith(MARK) and CITATION.search(piece):
                marks += tag.endswith("-start") - tag.endswith("-end")
            if not body or hidden:
                continue
            free = not fields and not marks
            if tag == "text:s":
                count = re.search(r'text:c="(\d+)"', piece)
                self.chars += [(" ", i, n, free) for n in range(int(count[1]) if count else 1)]
            elif tag in ("text:tab", "text:line-break"):
                self.chars.append(("\t" if tag == "text:tab" else " ", i, 0, free))
            elif tag in ("text:p", "text:h") and (closing or empty):
                if not fields:
                    self.chars.append(("\n", i, 0, False))
                    self.ends.append(i)
                else:
                    self.chars.append((" ", i, 0, False))
        self.visible = "".join(c for c, *_ in self.chars)

    def find(self, words: str) -> int:
        count = self.visible.count(words) if words else 0
        if count != 1:
            sys.exit(f"found {count} times, it must be once: {words[:80]!r}")
        return self.visible.index(words)

    def replace(self, old: str, new: str) -> str:
        start = self.find(old)
        chosen = self.chars[start:start + len(old)]
        if not all(free for *_, free in chosen):
            sys.exit("that text crosses a paragraph end, a citation or a field. Replace the parts around it.")
        gone: dict[int, set[int]] = {}
        for _, piece, offset, _ in chosen:
            gone.setdefault(piece, set()).add(offset)
        pieces = self.pieces[:]
        for piece, offsets in gone.items():
            first = piece == chosen[0][1]
            put = encode(new) if first else ""
            if piece % 2:  # a tag that stands for spaces
                total = len([c for c in self.chars if c[1] == piece])
                before = min(offsets)
                after = total - 1 - max(offsets)
                pieces[piece] = "<text:s/>" * before + put + "<text:s/>" * after
            else:
                raw = html.unescape(pieces[piece])
                pieces[piece] = html.escape(raw[:min(offsets)], quote=False) + put + html.escape(raw[max(offsets) + 1:], quote=False)
        return "".join(pieces)

    def after(self, anchor: str, new: str) -> str:
        start = self.find(anchor)
        idx = self.visible.count("\n", 0, start)
        if idx >= len(self.ends):
            sys.exit(f"anchor is not inside a paragraph: {anchor[:80]!r}")
        end = self.ends[idx]
        tag = re.match(r"</?(text:[ph])", self.pieces[end])[1]
        depth, opening = 1, end
        while depth:  # back to the tag that opens this paragraph, past any inside it
            opening -= 2
            if opening < 0:
                sys.exit("malformed ODT: unclosed paragraph tag")
            if re.match(rf"<{tag}\b", self.pieces[opening]) and not self.pieces[opening].endswith("/>"):
                depth -= 1
            elif self.pieces[opening] == f"</{tag}>":
                depth += 1
        same = re.sub(r"""\s(?:xml:id|text:id)=["'][^"']*["']""", "", self.pieces[opening])
        pieces = self.pieces[:]
        pieces[end] += f"{same}{encode(new)}</{tag}>"
        return "".join(pieces)


def encode(text: str) -> str:
    if "\n" in text:
        sys.exit("one paragraph at a time: the new text has a line break")
    text = html.escape(text, quote=False).replace("\t", "<text:tab/>")
    return re.sub(r"(?<= ) |^ | $", "<text:s/>", text)  # ODF drops spaces that repeat or stand at an edge


def main(argv: list[str]) -> None:
    if len(argv) not in (2, 3, 4) or argv[0] not in ("text", "replace", "after") or (argv[0] != "text") != (len(argv) == 4):
        sys.exit(__doc__)
    path = Path(argv[1])
    text = Text(read(path))
    if argv[0] == "text":
        for n, line in enumerate(text.visible.split("\n"), 1):
            if line.strip() and (len(argv) == 2 or argv[2] in line):
                print(f"{n:4} {line}")
        return
    print(f"backup: {write(path, getattr(text, argv[0])(argv[2], argv[3]))}")


if __name__ == "__main__":
    main(sys.argv[1:])
