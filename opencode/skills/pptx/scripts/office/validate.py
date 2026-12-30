"""Check a PowerPoint package for broken parts, relationships and slide XML faults.

Usage:
    python validate.py deck.pptx [--original src.pptx]
    python validate.py unpacked/
"""

import argparse
import math
import posixpath
import re
import sys
import tempfile
import zipfile
from pathlib import Path

from defusedxml import ElementTree

try:
    from .common import (
        SLIDE_REL_TYPE,
        folder_entries,
        opc_target,
        rels_source_part,
        rezip,
        safe_extract,
    )
except ImportError:
    from common import (
        SLIDE_REL_TYPE,
        folder_entries,
        opc_target,
        rels_source_part,
        rezip,
        safe_extract,
    )

DASHES = {
    "solid", "dot", "dash", "lgDash", "dashDot", "lgDashDot", "lgDashDotDot",
    "sysDash", "sysDot", "sysDashDot", "sysDashDotDot",
}
SLIDE_PART_RE = re.compile(
    r"ppt/(slides|slideLayouts|slideMasters|notesSlides|notesMasters|handoutMasters)/[^/]+\.xml$"
)
HEX = re.compile(r"[0-9A-Fa-f]{6}")


def local(tag):
    return tag.rsplit("}", 1)[-1]


def get_rid(element):
    for key, value in element.attrib.items():
        if key.startswith("{") and local(key) == "id":
            return value
    return None


def parse_xml(path):
    try:
        return ElementTree.parse(path).getroot()
    except Exception as error:
        raise ValueError(f"{path}: XML is not well-formed ({error}). Fix: restore valid XML") from None


def check_package(root, errors, verbose=False):
    files = {
        path.relative_to(root).as_posix(): path
        for path in root.rglob("*")
        if path.is_file()
    }
    xml_parts = {}
    for name, path in sorted(files.items()):
        if not name.endswith((".xml", ".rels")):
            continue
        try:
            xml_parts[name] = parse_xml(path)
        except ValueError as error:
            errors.append(f"{name}: {error}")

    defaults = {}
    overrides = {}
    if "[Content_Types].xml" in xml_parts:
        ct_root = xml_parts["[Content_Types].xml"]
        for element in ct_root:
            tag = local(element.tag)
            if tag == "Default":
                defaults[element.get("Extension", "").lower()] = element.get("ContentType", "")
            elif tag == "Override":
                part = element.get("PartName", "").lstrip("/")
                if part in overrides:
                    errors.append(
                        f"[Content_Types].xml: duplicate override for /{part}. Fix: keep one Override"
                    )
                overrides[part] = element.get("ContentType", "")
        for part in overrides:
            if part not in files:
                errors.append(
                    f"[Content_Types].xml: Override for /{part} points to a missing part. Fix: remove the Override"
                )
        for name in files:
            if name == "[Content_Types].xml":
                continue
            extension = name.rsplit(".", 1)[-1].lower() if "." in posixpath.basename(name) else ""
            if name not in overrides and extension not in defaults:
                errors.append(
                    f"[Content_Types].xml: no Default or Override for /{name}. Fix: add a matching entry"
                )
    else:
        errors.append("[Content_Types].xml: missing. Fix: add a valid content types part")

    for name, tree in sorted(xml_parts.items()):
        if not name.endswith(".rels"):
            continue
        source = rels_source_part(files[name], root)
        for rel in tree:
            if local(rel.tag) != "Relationship":
                continue
            target = rel.get("Target", "")
            mode = rel.get("TargetMode", "")
            try:
                part = opc_target(target, source, mode)
            except ValueError as error:
                errors.append(f"{name}: {error}. Fix: make the Target stay inside the package")
                continue
            if part and part not in files:
                errors.append(
                    f"{name}: relationship points to missing part {part}. Fix: restore the part or remove the relationship"
                )

    pres_name = "ppt/presentation.xml"
    pres_rels_name = "ppt/_rels/presentation.xml.rels"
    if pres_name not in xml_parts or pres_rels_name not in xml_parts:
        if pres_name not in files or pres_rels_name not in files:
            errors.append(
                "ppt/presentation.xml or its .rels is missing. Fix: restore the presentation part"
            )
    else:
        pres_rels = {}
        for rel in xml_parts[pres_rels_name]:
            if local(rel.tag) != "Relationship":
                continue
            rid = rel.get("Id")
            try:
                target = opc_target(
                    rel.get("Target", ""), pres_name, rel.get("TargetMode", "")
                )
            except ValueError:
                target = None
            if rid and target:
                pres_rels[rid] = (rel.get("Type", ""), target)
        for element in xml_parts[pres_name].iter():
            if local(element.tag) != "sldId":
                continue
            rid = get_rid(element)
            if not rid or rid not in pres_rels:
                errors.append(
                    f"ppt/presentation.xml: <p:sldId> references unknown relationship {rid!r}. Fix: add its relationship or remove the slide entry"
                )
                continue
            rtype, target = pres_rels[rid]
            if rtype != SLIDE_REL_TYPE:
                errors.append(
                    f"ppt/presentation.xml: relationship {rid} for <p:sldId> is not a slide relationship. Fix: point it at the slide part"
                )
            if target not in files:
                errors.append(
                    f"ppt/presentation.xml: <p:sldId> target {target} is missing. Fix: restore the slide or remove the entry"
                )

    for name, path in sorted(files.items()):
        if not SLIDE_PART_RE.match(name):
            continue
        rels_name = f"{posixpath.dirname(name)}/_rels/{posixpath.basename(name)}.rels"
        if name.startswith("ppt/slides/") and rels_name not in files:
            errors.append(
                f"{name}: missing relationship part. Fix: create its .rels with a slideLayout relationship"
            )
        tree = xml_parts.get(name)
        if tree is None:
            continue
        check_slide(name, tree, errors)
        if name.startswith("ppt/slides/") and rels_name in xml_parts:
            layouts = [
                rel
                for rel in xml_parts[rels_name]
                if local(rel.tag) == "Relationship"
                and rel.get("Type", "").endswith("/slideLayout")
            ]
            if not layouts:
                errors.append(
                    f"{name}: no slideLayout relationship. Fix: add one pointing at a layout in ppt/slideLayouts"
                )
    if verbose:
        print(f"Checked {len(files)} parts")


def check_slide(name, tree, errors):
    parents = {child: parent for parent in tree.iter() for child in parent}
    for element in tree.iter():
        tag = local(element.tag)
        if tag == "tblPr":
            count = sum(1 for child in element if local(child.tag) == "tableStyleId")
            if count > 1:
                errors.append(
                    f"{name}: two <a:tableStyleId> in one <a:tblPr>. Fix: keep one"
                )
        elif tag == "srgbClr":
            value = element.get("val")
            if value is not None and not HEX.fullmatch(value):
                errors.append(
                    f"{name}: colour <a:srgbClr val={value!r}> is not six hex digits. Fix: use a six-digit hex colour"
                )
        elif tag == "txBody":
            if not list(element):
                errors.append(
                    f"{name}: a <p:txBody> has no children. Fix: remove the empty text body or add a paragraph"
                )
        elif tag == "miter":
            limit = element.get("lim")
            try:
                number = float(limit)
                bad = not math.isfinite(number)
            except (TypeError, ValueError):
                bad = True
            if bad:
                errors.append(
                    f"{name}: a line join has lim={limit!r}. Fix: set a finite lim or remove the join"
                )
        elif tag == "overrideClrMapping":
            if parents.get(element) is None or local(parents[element].tag) != "clrMapOvr":
                errors.append(
                    f"{name}: <p:overrideClrMapping> is in a position the schema forbids. Fix: place it under <p:clrMapOvr>"
                )
        elif tag == "nvGrpSpPr":
            if not list(element):
                errors.append(
                    f"{name}: a <p:nvGrpSpPr> has no children. Fix: add cNvPr, cNvGrpSpPr and nvPr"
                )
        elif tag in {"off", "ext", "chOff", "chExt"}:
            for attr in ("x", "y", "cx", "cy"):
                if attr not in element.attrib:
                    continue
                try:
                    value = float(element.get(attr))
                    bad = not math.isfinite(value)
                except (TypeError, ValueError):
                    bad = True
                if bad:
                    errors.append(
                        f"{name}: <{tag}> {attr}={element.get(attr)!r} is not a number. Fix: use finite numbers"
                    )
        elif tag == "prstDash":
            value = (element.get("val") or "").strip()
            if value not in DASHES:
                errors.append(
                    f"{name}: <a:prstDash val={value!r}> is not a dash style. Fix: use one of {', '.join(sorted(DASHES))}"
                )

    timings = [element for element in tree.iter() if local(element.tag) == "timing"]
    if not timings:
        return
    shape_ids = {
        element.get("id")
        for element in tree.iter()
        if local(element.tag) == "cNvPr" and element.get("id")
    }
    stranded = set()
    for timing in timings:
        for element in timing.iter():
            if local(element.tag) in {"spTgt", "bldP", "bldGraphic"}:
                spid = element.get("spid")
                if spid and spid not in shape_ids:
                    stranded.add(spid)
    for spid in sorted(stranded):
        errors.append(
            f"{name}: <p:timing> animates missing shape id {spid}. Fix: delete the slide's whole <p:timing> element or restore the shape"
        )


def check_against_original(root, original_path, errors):
    try:
        with zipfile.ZipFile(original_path) as orig_zip:
            orig_pres = ElementTree.fromstring(orig_zip.read("ppt/presentation.xml"))
    except Exception as error:
        errors.append(f"original template {original_path}: cannot read ppt/presentation.xml ({error})")
        return
    pres_path = root / "ppt" / "presentation.xml"
    if not pres_path.is_file():
        return
    try:
        curr_pres = parse_xml(pres_path)
    except ValueError:
        return
    orig_sz = next((el for el in orig_pres.iter() if local(el.tag) == "sldSz"), None)
    curr_sz = next((el for el in curr_pres.iter() if local(el.tag) == "sldSz"), None)
    if orig_sz is not None and curr_sz is not None:
        if (orig_sz.get("cx"), orig_sz.get("cy")) != (curr_sz.get("cx"), curr_sz.get("cy")):
            errors.append(
                f"ppt/presentation.xml: slide size ({curr_sz.get('cx')}x{curr_sz.get('cy')}) "
                f"differs from --original ({orig_sz.get('cx')}x{orig_sz.get('cy')}). Fix: keep the template slide size"
            )


def main():
    parser = argparse.ArgumentParser(description="Validate PowerPoint package structure and slide XML.")
    parser.add_argument("path", help="Packed .pptx/.potx file or unpacked directory")
    parser.add_argument("--original", default=None, help="Original template file")
    parser.add_argument("-v", "--verbose", action="store_true")
    parser.add_argument("--auto-repair", action="store_true", help="Remove folder entries from a packed ZIP")
    args = parser.parse_args()

    path = Path(args.path)
    if not path.exists():
        print(f"Error: {path} does not exist", file=sys.stderr)
        sys.exit(2)
    if args.original:
        original = Path(args.original)
        if not original.is_file():
            print(f"Error: {original} is not a file", file=sys.stderr)
            sys.exit(2)

    errors = []
    temp_dir = None
    packed = None
    folders = []
    if path.is_file():
        if path.suffix.lower() not in (".pptx", ".potx"):
            print(
                "No XSD schema validation is performed for this file type. "
                "For formula errors use scripts/recalc.py instead."
            )
            sys.exit(0)
        packed = path
        temp_dir = tempfile.TemporaryDirectory()
        root = Path(temp_dir.name)
        try:
            folders = folder_entries(packed)
            with zipfile.ZipFile(packed) as archive:
                safe_extract(archive, root)
        except Exception as error:
            temp_dir.cleanup()
            print(f"Error: cannot unpack {packed}: {error}", file=sys.stderr)
            sys.exit(2)
    elif path.is_dir():
        root = path
    else:
        print(f"Error: {path} is not a directory or Office file", file=sys.stderr)
        sys.exit(2)

    try:
        check_package(root, errors, verbose=args.verbose)
        if args.original:
            check_against_original(root, Path(args.original), errors)
        if folders:
            if args.auto_repair and packed is not None:
                rezip(root, packed)
                print(f"Removed {len(folders)} folder entries from the ZIP and rewrote {packed}")
            else:
                print(
                    f"Note: {len(folders)} folder entries in the ZIP. Remove them with: "
                    f"zip -dq {packed} '*/'"
                )
        if errors:
            for message in errors:
                print(f"FAIL: {message}")
            sys.exit(1)
        print("All validations PASSED!")
    finally:
        if temp_dir is not None:
            temp_dir.cleanup()


if __name__ == "__main__":
    main()
