"""Small OOXML package helpers shared by the PPTX scripts."""

import os
import posixpath
import re
import stat
import tempfile
import urllib.parse
import zipfile
from pathlib import Path, PureWindowsPath

SCHEME_RE = re.compile(r"^[A-Za-z][A-Za-z0-9+.\-]*:")
SLIDE_REL_TYPE = "http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide"


def opc_target(target, source_part, target_mode=""):
    if not target or target_mode.lower() == "external":
        return None
    target = urllib.parse.unquote(target)
    if SCHEME_RE.match(target):
        return None
    if "\\" in target:
        raise ValueError(f"relationship target is not a POSIX part name: {target!r}")
    if target.startswith("/"):
        joined = target.lstrip("/")
    else:
        joined = posixpath.join(posixpath.dirname(source_part), target)
    parts = []
    for segment in posixpath.normpath(joined).split("/"):
        if segment in ("", "."):
            continue
        if segment == "..":
            if not parts:
                raise ValueError(f"relationship target escapes the package: {target!r}")
            parts.pop()
        else:
            parts.append(segment)
    if not parts:
        raise ValueError(f"relationship target resolves to nothing: {target!r}")
    name = "/".join(parts)
    if PureWindowsPath(name).anchor:
        raise ValueError(f"relationship target is not a part name: {target!r}")
    return name


def rels_source_part(rels_file, root):
    owner = rels_file.parent.parent.relative_to(root).as_posix()
    base = rels_file.name[: -len(".rels")]
    part = posixpath.join("" if owner == "." else owner, base)
    return part


MAX_EXTRACT_ENTRIES = 10_000
MAX_EXTRACT_BYTES = 500 * 1024 * 1024


def safe_extract(archive, dest):
    dest = dest.resolve()
    items = archive.infolist()
    if len(items) > MAX_EXTRACT_ENTRIES:
        raise ValueError(f"archive has too many entries ({len(items)} > {MAX_EXTRACT_ENTRIES})")
    total_bytes = 0
    for item in items:
        if stat.S_ISLNK(item.external_attr >> 16):
            raise ValueError(f"symlink archive entry not allowed: {item.filename!r}")
        if PureWindowsPath(item.filename).anchor:
            raise ValueError(f"unsafe archive entry: {item.filename!r}")
        target = (dest / item.filename).resolve()
        if not target.is_relative_to(dest):
            raise ValueError(f"unsafe archive entry: {item.filename!r}")
        total_bytes += item.file_size
        if total_bytes > MAX_EXTRACT_BYTES:
            raise ValueError(f"archive exceeds uncompressed size limit ({MAX_EXTRACT_BYTES} bytes)")
        archive.extract(item, dest)


def folder_entries(package):
    with zipfile.ZipFile(package) as archive:
        return [item.filename for item in archive.infolist() if item.is_dir()]


def rezip(src_dir, out_path):
    files = sorted(path for path in src_dir.rglob("*") if path.is_file())
    content_types = src_dir / "[Content_Types].xml"
    handle, temp_name = tempfile.mkstemp(
        prefix=out_path.name + ".", suffix=".tmp", dir=out_path.parent
    )
    temp_path = Path(temp_name)
    try:
        with os.fdopen(handle, "wb") as stream:
            with zipfile.ZipFile(stream, "w", zipfile.ZIP_DEFLATED) as archive:
                if content_types.exists():
                    archive.write(
                        content_types,
                        content_types.relative_to(src_dir),
                        compress_type=zipfile.ZIP_STORED,
                    )
                for path in files:
                    if path != content_types:
                        archive.write(path, path.relative_to(src_dir))
        mode = out_path.stat().st_mode & 0o777 if out_path.exists() else 0o644
        os.chmod(temp_path, mode)
        os.replace(temp_path, out_path)
    finally:
        if temp_path.exists():
            temp_path.unlink()
