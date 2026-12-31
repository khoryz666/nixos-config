"""Duplicate a slide or add one from a layout, updating all package bookkeeping.

Usage:
    python add_slide.py unpacked/ slide2.xml [--after slideN.xml]
    python add_slide.py unpacked/ slideLayout3.xml
    python add_slide.py deck.pptx slide2.xml [-o out.pptx]
"""

import argparse
import posixpath
import re
import shutil
import sys
import tempfile
import zipfile
from pathlib import Path

from office.common import SLIDE_REL_TYPE, opc_target, rezip, safe_extract

MINIMAL_SLIDE = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr></p:spTree></p:cSld>
  <p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>
</p:sld>'''

RELATIONSHIP_RE = re.compile(r"<Relationship\b[^>]*?(?:/>|>.*?</Relationship\s*>)", re.DOTALL)
SLIDE_XML = "application/vnd.openxmlformats-officedocument.presentationml.slide+xml"
TAGS_XML = "application/vnd.openxmlformats-officedocument.presentationml.tags+xml"
SHARED_TYPES = {"chart", "diagramData", "oleObject", "package"}


def die(message):
    print(f"Error: {message}", file=sys.stderr)
    sys.exit(1)


def next_slide_number(slides_dir):
    numbers = [
        int(match.group(1))
        for path in slides_dir.glob("slide*.xml")
        if (match := re.fullmatch(r"slide(\d+)\.xml", path.name))
    ]
    return max(numbers, default=0) + 1


def rel_attr(element, name):
    match = re.search(rf'\b{name}="([^"]*)"', element)
    return match.group(1) if match else None


def find_slide_rel(rels_xml, slide_name):
    for element in RELATIONSHIP_RE.findall(rels_xml):
        if rel_attr(element, "Type") != SLIDE_REL_TYPE:
            continue
        target = rel_attr(element, "Target")
        if not target:
            continue
        try:
            part = opc_target(target, "ppt/presentation.xml", rel_attr(element, "TargetMode") or "")
        except ValueError:
            continue
        if part == f"ppt/slides/{slide_name}":
            return rel_attr(element, "Id")
    return None


def precheck(unpacked, after, dest):
    pres_path = unpacked / "ppt" / "presentation.xml"
    if not pres_path.exists():
        die(f"{pres_path} not found — is this an unpacked PPTX?")
    xml = pres_path.read_text(encoding="utf-8")
    if not (
        "</p:sldIdLst>" in xml
        or re.search(r"<p:sldIdLst\s*/>", xml)
        or "</p:sldMasterIdLst>" in xml
    ):
        die("presentation.xml has no <p:sldIdLst> (or <p:sldMasterIdLst> to anchor a new one)")

    stale = []
    content_types = unpacked / "[Content_Types].xml"
    if content_types.exists() and f'PartName="/ppt/slides/{dest}"' in content_types.read_text(encoding="utf-8"):
        stale.append("[Content_Types].xml")
    pres_rels = unpacked / "ppt" / "_rels" / "presentation.xml.rels"
    if pres_rels.exists() and find_slide_rel(pres_rels.read_text(encoding="utf-8"), dest):
        stale.append("presentation.xml.rels")
    if stale:
        die(
            f"{dest} is still registered in {' and '.join(stale)} but absent from ppt/slides/ "
            f"— run clean.py first"
        )
    if not after:
        return None
    rid = rid_for_slide(unpacked, after)
    if not re.search(rf'<p:sldId\b[^>]*r:id="{re.escape(rid)}"[^>]*>', xml):
        die(f"{after} ({rid}) is not listed in <p:sldIdLst>")
    return rid


def rid_for_slide(unpacked, slide_name):
    rels_path = unpacked / "ppt" / "_rels" / "presentation.xml.rels"
    if not rels_path.exists():
        die("presentation.xml.rels not found")
    rid = find_slide_rel(rels_path.read_text(encoding="utf-8"), slide_name)
    if not rid:
        die(f"{slide_name} has no relationship in presentation.xml.rels")
    return rid


def add_content_type(unpacked, part, content_type):
    path = unpacked / "[Content_Types].xml"
    xml = path.read_text(encoding="utf-8")
    if f'PartName="/{part}"' in xml:
        return
    entry = f'<Override PartName="/{part}" ContentType="{content_type}"/>'
    path.write_text(xml.replace("</Types>", f"  {entry}\n</Types>"), encoding="utf-8")


def add_presentation_rel(unpacked, dest):
    rels_path = unpacked / "ppt" / "_rels" / "presentation.xml.rels"
    rels = rels_path.read_text(encoding="utf-8")
    existing = find_slide_rel(rels, dest)
    if existing:
        return existing
    pres = (unpacked / "ppt" / "presentation.xml").read_text(encoding="utf-8")
    used = {int(value) for value in re.findall(r'\bId="rId(\d+)"', rels)}
    used |= {int(value) for value in re.findall(r'\br:id="rId(\d+)"', pres)}
    rid = f"rId{max(used) + 1 if used else 1}"
    entry = (
        f'<Relationship Id="{rid}" '
        f'Type="{SLIDE_REL_TYPE}" Target="slides/{dest}"/>'
    )
    if "</Relationships>" in rels:
        updated = rels.replace("</Relationships>", f"  {entry}\n</Relationships>", 1)
    elif re.search(r"<Relationships\b[^>]*/>", rels):
        updated = re.sub(
            r"(<Relationships\b[^>]*?)/>",
            rf"\1>\n  {entry}\n</Relationships>",
            rels,
            count=1,
        )
    else:
        die("presentation.xml.rels has no <Relationships> element")
    rels_path.write_text(updated, encoding="utf-8")
    return rid


def next_slide_id(unpacked):
    xml = (unpacked / "ppt" / "presentation.xml").read_text(encoding="utf-8")
    used = {int(value) for value in re.findall(r'<p:sldId[^>]*\bid="(\d+)"', xml)}
    candidate = max((value for value in used if value >= 256), default=255) + 1
    if candidate <= 2147483647 and candidate not in used:
        return candidate
    for value in range(256, 2147483648):
        if value not in used:
            return value
    die("no slide id available in [256, 2147483647] — the deck is full")


def insert_slide_id(unpacked, slide_id, rid, after_rid):
    path = unpacked / "ppt" / "presentation.xml"
    xml = path.read_text(encoding="utf-8")
    entry = f'<p:sldId id="{slide_id}" r:id="{rid}"/>'
    if f'r:id="{rid}"' in xml:
        die(f"presentation.xml already references {rid}; refusing to add a duplicate")

    if after_rid:
        match = re.search(rf'<p:sldId\b[^>]*r:id="{re.escape(after_rid)}"[^>]*>', xml)
        if not match:
            die(f"{after_rid} is not listed in <p:sldIdLst>")
        end = match.end()
        if not match.group(0).endswith("/>"):
            close = xml.find("</p:sldId>", end)
            if close == -1:
                die(f"unclosed <p:sldId> for {after_rid} in presentation.xml")
            end = close + len("</p:sldId>")
        xml = xml[:end] + entry + xml[end:]
    elif "</p:sldIdLst>" in xml:
        xml = xml.replace("</p:sldIdLst>", f"{entry}</p:sldIdLst>", 1)
    elif re.search(r"<p:sldIdLst\s*/>", xml):
        xml = re.sub(r"<p:sldIdLst\s*/>", f"<p:sldIdLst>{entry}</p:sldIdLst>", xml, count=1)
    elif "</p:sldMasterIdLst>" in xml:
        xml = xml.replace(
            "</p:sldMasterIdLst>",
            f"</p:sldMasterIdLst><p:sldIdLst>{entry}</p:sldIdLst>",
            1,
        )
    else:
        die("presentation.xml has no <p:sldIdLst> (or <p:sldMasterIdLst> to anchor a new one)")

    path.write_text(xml, encoding="utf-8")
    inner = re.search(r"<p:sldIdLst\b[^>]*>(.*)</p:sldIdLst>", xml, re.DOTALL)
    entries = re.findall(r"<p:sldId\b[^>]*>", inner.group(1)) if inner else []
    position = next(
        (index for index, element in enumerate(entries, 1) if f'r:id="{rid}"' in element),
        len(entries),
    )
    return position, len(entries)


def count_slide_in_app(unpacked):
    path = unpacked / "docProps" / "app.xml"
    if not path.is_file():
        return
    xml = path.read_text(encoding="utf-8", errors="replace")
    match = re.search(r"(<Slides>)(\d+)(</Slides>)", xml)
    if match:
        updated = xml[: match.start(2)] + str(int(match.group(2)) + 1) + xml[match.end(2) :]
        path.write_text(updated, encoding="utf-8")


def register_slide(unpacked, dest, source_desc, after_rid):
    add_content_type(unpacked, f"ppt/slides/{dest}", SLIDE_XML)
    rid = add_presentation_rel(unpacked, dest)
    slide_id = next_slide_id(unpacked)
    position, total = insert_slide_id(unpacked, slide_id, rid, after_rid)
    count_slide_in_app(unpacked)
    print(f"Created ppt/slides/{dest} from {source_desc}")
    print(
        f'Inserted <p:sldId id="{slide_id}" r:id="{rid}"/> into <p:sldIdLst> '
        f"at position {position} of {total}"
    )


def own_tags(unpacked, element, slide_part):
    target = rel_attr(element, "Target")
    try:
        source = opc_target(target, slide_part) if target else None
    except ValueError:
        source = None
    if not source or not (unpacked / source).is_file():
        return element
    tags_dir = (unpacked / source).parent
    content_types = (unpacked / "[Content_Types].xml").read_text(encoding="utf-8")
    names = [path.name for path in tags_dir.iterdir()] + re.findall(
        r'PartName="[^"]*/([^/"]+)"', content_types
    )
    taken = [
        int(match.group(1))
        for name in names
        if (match := re.fullmatch(r"tag(\d{1,9})\.xml", name, re.IGNORECASE))
    ]
    copy = tags_dir / f"tag{max(taken, default=0) + 1}.xml"
    shutil.copy2(unpacked / source, copy)
    part = copy.relative_to(unpacked).as_posix()
    add_content_type(unpacked, part, TAGS_XML)
    relative = posixpath.relpath(part, posixpath.dirname(slide_part))
    return re.sub(r"""\bTarget=(["'])[^"']*\1""", f'Target="{relative}"', element, count=1)


def duplicate_slide(unpacked, source, after):
    if not re.fullmatch(r"slide\d+\.xml", source):
        die(f"invalid source slide name: {source!r} (expected slideN.xml)")
    slides_dir = unpacked / "ppt" / "slides"
    rels_dir = slides_dir / "_rels"
    source_slide = (slides_dir / source).resolve()
    if source_slide.parent != slides_dir.resolve() or not source_slide.is_file():
        die(f"{slides_dir / source} not found")
    dest = f"slide{next_slide_number(slides_dir)}.xml"
    after_rid = precheck(unpacked, after, dest)
    shutil.copy2(source_slide, slides_dir / dest)

    source_rels = rels_dir / f"{source}.rels"
    shared = []
    if source_rels.exists():
        rels = source_rels.read_text(encoding="utf-8")

        def keep_or_copy(match):
            element = match.group(0)
            if rel_attr(element, "Type") == "http://schemas.openxmlformats.org/officeDocument/2006/relationships/notesSlide":
                return ""
            if rel_attr(element, "Type") == "http://schemas.openxmlformats.org/officeDocument/2006/relationships/tags":
                return own_tags(unpacked, element, f"ppt/slides/{dest}")
            return element

        rels = RELATIONSHIP_RE.sub(keep_or_copy, rels)
        (rels_dir / f"{dest}.rels").write_text(rels, encoding="utf-8")
        shared = sorted(
            {
                match.group(1)
                for element in RELATIONSHIP_RE.findall(rels)
                if (match := re.search(r'Type="[^"]*/relationships/(\w+)"', element))
                and match.group(1) in SHARED_TYPES
            }
        )

    register_slide(unpacked, dest, source, after_rid)
    if shared:
        print(
            f"Note: {dest} shares its {', '.join(shared)} part(s) with {source} "
            f"(they are referenced, not copied) — editing those parts changes both slides"
        )
    return dest


def create_from_layout(unpacked, layout_file, after):
    slides_dir = unpacked / "ppt" / "slides"
    layout_path = unpacked / "ppt" / "slideLayouts" / layout_file
    if not layout_path.exists():
        die(f"{layout_path} not found")
    dest = f"slide{next_slide_number(slides_dir)}.xml"
    after_rid = precheck(unpacked, after, dest)
    slides_dir.mkdir(parents=True, exist_ok=True)
    (slides_dir / dest).write_text(MINIMAL_SLIDE, encoding="utf-8")
    rels_dir = slides_dir / "_rels"
    rels_dir.mkdir(exist_ok=True)
    rels = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\n'
        f'  <Relationship Id="rId1" '
        f'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" '
        f'Target="../slideLayouts/{layout_file}"/>\n'
        "</Relationships>"
    )
    (rels_dir / f"{dest}.rels").write_text(rels, encoding="utf-8")
    register_slide(unpacked, dest, layout_file, after_rid)
    return dest


def add_slide(unpacked, source, after):
    if re.fullmatch(r"slideLayout\d+\.xml", source):
        return create_from_layout(unpacked, source, after)
    return duplicate_slide(unpacked, source, after)


def add_to_package(package, source, after, output):
    target = output or package
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        with zipfile.ZipFile(package) as archive:
            safe_extract(archive, root)
        dest = add_slide(root, source, after)
        rezip(root, target)
    print(f"Wrote {target} — the new slide is ppt/slides/{dest} inside it (unpack to edit its content)")
    return dest


def main():
    parser = argparse.ArgumentParser(
        description="Add a slide to a PPTX by duplicating one or instantiating a layout."
    )
    parser.add_argument("target", help="Unpacked PPTX directory OR a .pptx/.potx file")
    parser.add_argument("source", help="slideN.xml or slideLayoutN.xml")
    parser.add_argument("--after", metavar="SLIDE")
    parser.add_argument("-o", "--output")
    args = parser.parse_args()

    target = Path(args.target)
    if target.is_dir():
        if args.output:
            parser.error("--output is only valid for .pptx/.potx input; a directory is modified in place")
        add_slide(target, args.source, args.after)
    elif target.is_file() and target.suffix.lower() in (".pptx", ".potx"):
        try:
            add_to_package(
                target, args.source, args.after, Path(args.output) if args.output else None
            )
        except (OSError, ValueError, zipfile.BadZipFile) as error:
            die(str(error))
    else:
        die(f"{target} is neither a directory nor a .pptx/.potx file")


if __name__ == "__main__":
    main()
