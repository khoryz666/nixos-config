#!/usr/bin/env python3
"""Self-test for add_slide.py, clean.py and office.common."""

import tempfile
from pathlib import Path

import add_slide
import clean
from office.common import opc_target

CONTENT_TYPES = """<?xml version="1.0" encoding="UTF-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
  <Override PartName="/ppt/slides/slide1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>
</Types>
"""
PRESENTATION = """<?xml version="1.0" encoding="UTF-8"?>
<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"
  xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:sldIdLst><p:sldId id="256" r:id="rId2"/></p:sldIdLst>
</p:presentation>
"""
PRESENTATION_RELS = """<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide1.xml"/>
</Relationships>
"""
SLIDE = """<?xml version="1.0" encoding="UTF-8"?>
<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"
  xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld><p:spTree>
    <p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>
    <p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>
  </p:spTree></p:cSld>
  <p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>
</p:sld>
"""
APP = """<?xml version="1.0" encoding="UTF-8"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"><Slides>1</Slides></Properties>
"""


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def make_unpacked(root):
    write(root / "[Content_Types].xml", CONTENT_TYPES)
    write(root / "ppt/presentation.xml", PRESENTATION)
    write(root / "ppt/_rels/presentation.xml.rels", PRESENTATION_RELS)
    write(root / "ppt/slides/slide1.xml", SLIDE)
    write(root / "docProps/app.xml", APP)


assert opc_target("slides/slide1.xml", "ppt/presentation.xml") == "ppt/slides/slide1.xml"
try:
    opc_target("../../evil.xml", "ppt/presentation.xml")
    raise AssertionError("escaping target accepted")
except ValueError:
    pass

with tempfile.TemporaryDirectory() as temp:
    root = Path(temp)
    make_unpacked(root)
    add_slide.add_slide(root, "slide1.xml", None)
    assert (root / "ppt/slides/slide2.xml").read_text() == SLIDE
    assert 'PartName="/ppt/slides/slide2.xml"' in (root / "[Content_Types].xml").read_text()
    assert 'r:id="rId3"' in (root / "ppt/presentation.xml").read_text()
    assert "<Slides>2</Slides>" in (root / "docProps/app.xml").read_text()

    write(root / "ppt/slides/slide9.xml", SLIDE)
    write(
        root / "[Content_Types].xml",
        (root / "[Content_Types].xml").read_text().replace(
            "</Types>",
            '<Override PartName="/ppt/slides/slide9.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/></Types>',
        ),
    )
    removed = clean.clean(root)
    assert removed == ["ppt/slides/slide9.xml"], removed
    assert not (root / "ppt/slides/slide9.xml").exists()
    assert "slide9.xml" not in (root / "[Content_Types].xml").read_text()

print("ok")
