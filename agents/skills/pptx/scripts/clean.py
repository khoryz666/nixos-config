"""Remove unreferenced parts from an unpacked PPTX directory.

Usage: python clean.py unpacked/
"""

import posixpath
import re
import shutil
import sys
from pathlib import Path

from office.common import SLIDE_REL_TYPE, opc_target, rels_source_part

REL_RE = re.compile(r"<Relationship\b[^>]*?(?:/>|>.*?</Relationship\s*>)", re.DOTALL)


class RefusedToClean(Exception):
    pass


def attr(element, name):
    match = re.search(rf'\b{name}="([^"]*)"', element)
    return match.group(1) if match else None


def relationship_entries(rels_path, root):
    source = rels_source_part(rels_path, root)
    xml = rels_path.read_text(encoding="utf-8")
    entries = []
    for element in REL_RE.findall(xml):
        target = opc_target(attr(element, "Target") or "", source, attr(element, "TargetMode") or "")
        rid = attr(element, "Id")
        rtype = attr(element, "Type")
        if target:
            entries.append((element, rid, rtype, target))
    return entries


def slides_in_lst(root):
    pres = root / "ppt" / "presentation.xml"
    rels_path = root / "ppt" / "_rels" / "presentation.xml.rels"
    if not pres.exists() or not rels_path.exists():
        return set()
    by_id = {
        rid: target
        for _, rid, rtype, target in relationship_entries(rels_path, root)
        if rtype == SLIDE_REL_TYPE
    }
    rids = re.findall(r'<p:sldId[^>]*r:id="([^"]+)"', pres.read_text(encoding="utf-8"))
    return {posixpath.basename(by_id[rid]) for rid in rids if rid in by_id}


def remove_orphan_slides(root):
    slides_dir = root / "ppt" / "slides"
    if not slides_dir.exists():
        return []
    referenced = slides_in_lst(root)
    on_disk = sorted(slides_dir.glob("slide*.xml"))
    pres = root / "ppt" / "presentation.xml"
    listed = (
        re.findall(r'<p:sldId[^>]*r:id="([^"]+)"', pres.read_text(encoding="utf-8"))
        if pres.exists()
        else []
    )
    if on_disk and not any(path.name in referenced for path in on_disk) and listed:
        raise RefusedToClean(
            f"<p:sldIdLst> lists {len(listed)} slide(s) and none of the {len(on_disk)} "
            "slide(s) on disk match any of them. Refusing to delete them all — this is a "
            "parse failure, not an empty deck."
        )

    removed = []
    for slide in on_disk:
        if slide.name in referenced:
            continue
        slide.unlink()
        removed.append(slide.relative_to(root).as_posix())
        rels = slides_dir / "_rels" / f"{slide.name}.rels"
        if rels.exists():
            rels.unlink()
            removed.append(rels.relative_to(root).as_posix())

    rels_path = root / "ppt" / "_rels" / "presentation.xml.rels"
    if rels_path.exists():
        xml = rels_path.read_text(encoding="utf-8")
        changed = False

        def drop_orphan(match):
            nonlocal changed
            element = match.group(0)
            if attr(element, "Type") != SLIDE_REL_TYPE:
                return element
            target = attr(element, "Target")
            try:
                part = opc_target(target or "", "ppt/presentation.xml", attr(element, "TargetMode") or "")
            except ValueError:
                return element
            if part and (posixpath.basename(part) not in referenced or not (root / part).exists()):
                changed = True
                return ""
            return element

        xml = REL_RE.sub(drop_orphan, xml)
        if changed:
            rels_path.write_text(xml, encoding="utf-8")

    app_xml = root / "docProps" / "app.xml"
    if app_xml.is_file():
        app_text = app_xml.read_text(encoding="utf-8", errors="replace")
        remaining = sum(1 for name in referenced if (slides_dir / name).exists())
        updated_app = re.sub(r"(<Slides>)\d+(</Slides>)", rf"\g<1>{remaining}\g<2>", app_text, count=1)
        if updated_app != app_text:
            app_xml.write_text(updated_app, encoding="utf-8")
    return removed


def remove_trash(root):
    trash = root / "[trash]"
    removed = []
    if trash.is_dir():
        for path in trash.iterdir():
            if path.is_file():
                removed.append(path.relative_to(root).as_posix())
                path.unlink()
        shutil.rmtree(trash, ignore_errors=True)
    return removed


def referenced_files(root):
    referenced = set()
    for rels_path in root.rglob("*.rels"):
        for _, _, _, target in relationship_entries(rels_path, root):
            referenced.add(target)
    return referenced


def remove_orphan_rels(root):
    removed = []
    for name in ("charts", "diagrams", "drawings"):
        rels_dir = root / "ppt" / name / "_rels"
        if not rels_dir.exists():
            continue
        for rels_path in rels_dir.glob("*.rels"):
            resource = rels_path.parent.parent / rels_path.name[: -len(".rels")]
            if not resource.exists():
                rels_path.unlink()
                removed.append(rels_path.relative_to(root).as_posix())
    return removed


def remove_orphan_parts(root, referenced):
    removed = []
    for name in ("media", "embeddings", "charts", "diagrams", "tags", "drawings", "ink"):
        directory = root / "ppt" / name
        if not directory.exists():
            continue
        for path in directory.glob("*"):
            if path.is_file():
                rel = path.relative_to(root).as_posix()
                if rel not in referenced:
                    path.unlink()
                    removed.append(rel)

    theme_dir = root / "ppt" / "theme"
    if theme_dir.exists():
        for path in theme_dir.glob("theme*.xml"):
            rel = path.relative_to(root).as_posix()
            if rel not in referenced:
                path.unlink()
                removed.append(rel)
                rels = theme_dir / "_rels" / f"{path.name}.rels"
                if rels.exists():
                    rels.unlink()
                    removed.append(rels.relative_to(root).as_posix())

    notes_dir = root / "ppt" / "notesSlides"
    if notes_dir.exists():
        for path in notes_dir.glob("*.xml"):
            rel = path.relative_to(root).as_posix()
            if rel not in referenced:
                path.unlink()
                removed.append(rel)
        rels_dir = notes_dir / "_rels"
        if rels_dir.exists():
            for rels_path in rels_dir.glob("*.rels"):
                owner = notes_dir / rels_path.name[: -len(".rels")]
                if not owner.exists():
                    rels_path.unlink()
                    removed.append(rels_path.relative_to(root).as_posix())
    return removed


def update_content_types(root, removed):
    path = root / "[Content_Types].xml"
    if not path.exists():
        return

    def drop(match):
        element = match.group(0)
        part = (attr(element, "PartName") or "").lstrip("/")
        if not part:
            return element
        return "" if (part in removed or not (root / part).exists()) else element

    xml = path.read_text(encoding="utf-8")
    updated = re.sub(r"<Override\b[^>]*/>", drop, xml)
    if updated != xml:
        path.write_text(updated, encoding="utf-8")


def clean(root):
    removed = []
    if list(root.rglob("*.rels")) and not referenced_files(root):
        raise RefusedToClean(
            "no relationship in this package names a part we can resolve. "
            "Refusing to treat every file as unreferenced."
        )

    removed += remove_orphan_slides(root)
    removed += remove_trash(root)
    while True:
        gone = remove_orphan_rels(root)
        referenced = referenced_files(root)
        gone += remove_orphan_parts(root, referenced)
        removed += gone
        if not gone:
            break
    update_content_types(root, removed)
    return removed


def main():
    if len(sys.argv) != 2:
        print("Usage: python clean.py <unpacked_dir>", file=sys.stderr)
        print("Example: python clean.py unpacked/", file=sys.stderr)
        sys.exit(1)
    root = Path(sys.argv[1])
    if not root.exists():
        print(f"Error: {root} not found", file=sys.stderr)
        sys.exit(1)
    try:
        removed = clean(root)
    except (RefusedToClean, ValueError) as error:
        print(f"Error: {error}", file=sys.stderr)
        print("Nothing was deleted.", file=sys.stderr)
        sys.exit(1)
    if removed:
        print(f"Removed {len(removed)} unreferenced files:")
        for path in removed:
            print(f"  {path}")
    else:
        print("No unreferenced files found")


if __name__ == "__main__":
    main()
