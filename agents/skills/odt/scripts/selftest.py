#!/usr/bin/env python3
"""Self-test: change text in a small ODT without touching its citation or table of contents."""

from __future__ import annotations

import tempfile
import zipfile
from pathlib import Path

import odt

MARK = ('<text:reference-mark-start text:name="ZOTERO_ITEM x"/>[1]<text:reference-mark-end text:name="ZOTERO_ITEM x"/>')
XML = ('<?xml version="1.0"?><office:document-content><office:body><office:text>'
       '<text:table-of-content><text:p>Results</text:p></text:table-of-content>'
       '<text:h text:style-name="H1" xml:id="a">Results</text:h>'
       f'<text:p text:style-name="P1">It is <text:span text:style-name="B">ve</text:span>ry fast &amp; small {MARK}.</text:p>'
       '<text:p text:style-name="P2">Two<text:s text:c="2"/>spaces</text:p><text:p/>'
       '<text:p text:style-name="P3">Last</text:p></office:text></office:body></office:document-content>')


def stops(call, *args) -> bool:
    try:
        call(*args)
    except SystemExit:
        return True
    return False


def main() -> None:
    text = odt.Text(XML)
    assert text.visible == "Results\nIt is very fast & small [1].\nTwo  spaces\n\nLast\n", repr(text.visible)

    new = text.replace("very fast & small", "quick <enough>")
    assert odt.Text(new).visible.split("\n")[1] == "It is quick <enough> [1]."
    assert MARK in new and "quick &lt;enough&gt;" in new
    assert odt.Text(text.replace("Two  sp", "Four  p")).visible.split("\n")[2] == "Four  paces"
    assert odt.Text(text.replace("Two ", "One")).visible.split("\n")[2] == "One spaces"
    assert stops(text.replace, "small [1]", "x"), "changed a citation"
    assert stops(text.replace, "Results\nIt", "x"), "joined two paragraphs"
    assert stops(text.replace, "s", "x"), "text that occurs twice"

    for anchor, line, opening in (("small", 2, '<text:p text:style-name="P1">New'), ("Last", 5, '<text:p text:style-name="P3">New'),
                                  ("Results", 1, '<text:h text:style-name="H1">New')):
        new = text.after(anchor, "New")
        assert odt.Text(new).visible.split("\n")[line] == "New" and opening in new, anchor

    with tempfile.TemporaryDirectory() as tmp:
        file = Path(tmp) / "a.odt"
        with zipfile.ZipFile(file, "w") as z:
            z.writestr("mimetype", "application/vnd.oasis.opendocument.text")
            z.writestr("content.xml", XML, zipfile.ZIP_DEFLATED)
        before = file.read_bytes()
        backup = odt.write(file, new)
        assert backup.read_bytes() == before and odt.read(file) == new
        with zipfile.ZipFile(file) as z:
            assert z.infolist()[0].filename == "mimetype" and z.infolist()[0].compress_type == zipfile.ZIP_STORED
        (Path(tmp) / ".~lock.a.odt#").touch()
        assert stops(odt.write, file, XML) and odt.read(file) == new, "wrote to an open file"
    print("odt selftest ok")


if __name__ == "__main__":
    main()
