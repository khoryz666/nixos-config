"""Recalculate an xlsx workbook with LibreOffice and write the computed values back.

LibreOffice works on a copy. Only cached formula values are copied into the
original file, so formulas, styles and charts stay as they were.

Usage: python recalc.py out.xlsx [timeout_seconds]
"""

import contextlib
import copy
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import zipfile
from pathlib import Path
from xml.sax.saxutils import escape

from defusedxml import ElementTree as ET

from office.common import opc_target
from office.soffice import get_soffice_env, run_soffice

EXCEL_ERRORS = ("#VALUE!", "#DIV/0!", "#REF!", "#NAME?", "#NULL!", "#NUM!", "#N/A")
MAX_LOCATIONS = 100

RECALC_MACRO = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE script:module PUBLIC "-//OpenOffice.org//DTD OfficeDocument 1.0//EN" "module.dtd">
<script:module xmlns:script="http://openoffice.org/2000/script" script:name="Module1" script:language="StarBasic">
    Sub RecalculateAndSave()
      ThisComponent.calculateAll()
      ThisComponent.store()
      ThisComponent.close(True)
    End Sub
</script:module>"""

CELL_RE = re.compile(
    r"<(?P<prefix>(?:\w+:)?)c(?P<attrs>\s[^>]*?)(?:/>|>(?P<body>.*?)</(?P=prefix)c\s*>)",
    re.DOTALL,
)
FORMULA_RE = re.compile(r"<(?:\w+:)?f\b[^>]*?(?:/>|>.*?</(?:\w+:)?f\s*>)", re.DOTALL)
EXT_RE = re.compile(r"<(?:\w+:)?extLst\b.*?</(?:\w+:)?extLst\s*>", re.DOTALL)
ATTR_RE = re.compile(r'\s(?:t|vm)\s*=\s*"[^"]*"')


def local(tag):
    return tag.rsplit("}", 1)[-1]


def get_rid(element):
    for key, value in element.attrib.items():
        if key.startswith("{") and local(key) == "id":
            return value
    return None


def sheets_in(archive):
    workbook = ET.fromstring(archive.read("xl/workbook.xml"))
    rels_root = ET.fromstring(archive.read("xl/_rels/workbook.xml.rels"))
    rels = {}
    for rel in rels_root:
        if local(rel.tag) != "Relationship":
            continue
        try:
            target = opc_target(rel.get("Target", ""), "xl/workbook.xml", rel.get("TargetMode", ""))
        except ValueError:
            target = None
        if rel.get("Id") and target:
            rels[rel.get("Id")] = target
    sheets = []
    for element in workbook.iter():
        if local(element.tag) != "sheet":
            continue
        target = rels.get(get_rid(element))
        if target and target in archive.namelist():
            sheets.append((element.get("name"), target))
    return sheets


def shared_strings(archive):
    if "xl/sharedStrings.xml" not in archive.namelist():
        return []
    root = ET.fromstring(archive.read("xl/sharedStrings.xml"))
    strings = []
    for item in root:
        if local(item.tag) != "si":
            continue
        strings.append("".join(text.text or "" for text in item.iter() if local(text.tag) == "t"))
    return strings


def computed_values(archive):
    strings = shared_strings(archive)
    result = {}
    formulas = {}
    for name, part in sheets_in(archive):
        root = ET.fromstring(archive.read(part))
        cells = {}
        computed_formulas = {}
        for cell in root.iter():
            if local(cell.tag) != "c":
                continue
            coord = cell.get("r")
            if not coord:
                continue
            kind = cell.get("t") or "n"
            value = None
            inline = ""
            formula = None
            for child in cell:
                child_tag = local(child.tag)
                if child_tag == "v":
                    value = child.text or ""
                elif child_tag == "is":
                    inline = "".join(
                        text.text or "" for text in child.iter() if local(text.tag) == "t"
                    )
                elif child_tag == "f":
                    formula = child.text or ""
            if formula is not None:
                computed_formulas[coord] = formula
            if kind == "s" and value is not None:
                try:
                    text = strings[int(value)]
                except (ValueError, IndexError):
                    continue
                cells[coord] = ("str", text)
            elif kind == "inlineStr":
                cells[coord] = ("str", inline)
            elif kind in ("str", "b", "e"):
                if value is not None:
                    cells[coord] = (kind, value)
            elif value is not None:
                cells[coord] = ("n", value)
        result[name] = cells
        formulas[name] = computed_formulas
    return result, formulas


def formula_cells(archive):
    count = 0
    result = {}
    for name, part in sheets_in(archive):
        root = ET.fromstring(archive.read(part))
        formulas = {}
        for cell in root.iter():
            if local(cell.tag) != "c":
                continue
            for child in cell:
                if local(child.tag) == "f":
                    coord = cell.get("r")
                    if coord:
                        formulas[coord] = child.text or ""
                        count += 1
                    break
        result[name] = formulas
    return result, count


def calls_a_function(text):
    """Return called names outside quoted strings, without _xlfn prefixes."""
    text = re.sub(r'"(?:[^"]|"")*"', '""', text)
    names = re.findall(r"(?<![A-Za-z0-9_.])(_xlfn\.|_xlws\.)?([A-Za-z_][A-Za-z0-9_.]*)\s*\(", text)
    return [name for _, name in names]


def unsupported_formula(formula, computed_formula):
    if re.search(r"\[[^\]]+\][^!]*!", formula):
        return True
    return any(
        name != name.upper() for name in calls_a_function(computed_formula or "")
    )


def patch_sheet(xml, cells, missing, skip=()):
    def replace_cell(match):
        attrs = match.group("attrs") or ""
        body = match.group("body") or ""
        coord_match = re.search(r'\br="([^"]+)"', attrs)
        if not coord_match:
            return match.group(0)
        coord = coord_match.group(1)
        formula = FORMULA_RE.search(body)
        if formula is None:
            return match.group(0)
        if coord in skip or coord not in cells:
            missing.add(coord)
            return match.group(0)
        kind, text = cells[coord]
        if text is None:
            missing.add(coord)
            return match.group(0)
        clean_attrs = ATTR_RE.sub("", attrs)
        if kind != "n":
            clean_attrs += f' t="{kind}"'
        ext = EXT_RE.search(body)
        suffix = ext.group(0) if ext else ""
        prefix = match.group("prefix") or ""
        new_value = f"<{prefix}v>{escape(text)}</{prefix}v>" if kind in ("str", "e") else f"<{prefix}v>{text}</{prefix}v>"
        new_body = formula.group(0) + new_value + suffix
        return f"<{prefix}c{clean_attrs}>{new_body}</{prefix}c>"

    return CELL_RE.sub(replace_cell, xml)


def replace_parts(path, parts):
    handle, temp_name = tempfile.mkstemp(
        dir=os.path.dirname(path), prefix=".recalc-", suffix=Path(path).suffix
    )
    try:
        with (
            os.fdopen(handle, "wb") as stream,
            zipfile.ZipFile(path) as old,
            zipfile.ZipFile(stream, "w") as new,
        ):
            new.comment = old.comment
            for item in old.infolist():
                if item.filename in parts:
                    new.writestr(item, parts[item.filename])
                    continue
                with old.open(item) as source, new.open(copy.copy(item), "w") as target:
                    shutil.copyfileobj(source, target)
        shutil.copystat(path, temp_name)
        os.replace(temp_name, path)
    except BaseException:
        with contextlib.suppress(OSError):
            os.unlink(temp_name)
        raise


def write_cached_values(path, copy):
    with zipfile.ZipFile(path) as original, zipfile.ZipFile(copy) as computed:
        computed_by_sheet, computed_formulas = computed_values(computed)
        original_sheets = sheets_in(original)
        original_formulas = {}
        for name, part in original_sheets:
            root = ET.fromstring(original.read(part))
            original_formulas[name] = {
                cell.get("r"): child.text or ""
                for cell in root.iter()
                if local(cell.tag) == "c"
                for child in cell
                if local(child.tag) == "f"
            }
        parts = {}
        missing_by_sheet = {}
        for name, part in original_sheets:
            xml = original.read(part).decode("utf-8")
            skip = {
                coord
                for coord, formula in original_formulas.get(name, {}).items()
                if unsupported_formula(
                    formula, computed_formulas.get(name, {}).get(coord)
                )
            }
            missing = set()
            updated = patch_sheet(
                xml, computed_by_sheet.get(name, {}), missing, skip
            )
            if updated != xml:
                parts[part] = updated.encode("utf-8")
            if missing:
                missing_by_sheet[name] = {f"{name}!{coord}" for coord in missing}
    if parts:
        replace_parts(path, parts)
    return missing_by_sheet


def scan_errors(path, missing_by_sheet):
    from openpyxl import load_workbook

    details = {error: [] for error in EXCEL_ERRORS}
    not_computed = set()
    try:
        values = load_workbook(path, data_only=True, read_only=True)
    except Exception as error:
        raise ValueError(f"cannot read {path} with openpyxl: {error}") from None
    try:
        for sheet in values.worksheets:
            for row in sheet.iter_rows():
                for cell in row:
                    value = cell.value
                    if isinstance(value, str) and value in details:
                        details[value].append(f"{sheet.title}!{cell.coordinate}")
            for coord in missing_by_sheet.get(sheet.title, ()):
                not_computed.add(coord)
    finally:
        values.close()
    return details, sorted(not_computed)


def report(filename, details=None, total_formulas=0, not_computed=()):
    details = details or {error: [] for error in EXCEL_ERRORS}
    kept = list(not_computed)
    apart = set(kept)
    for error in details:
        if error == "#NAME?":
            details[error] = [item for item in details[error] if item not in apart]
    total_errors = sum(len(locations) for locations in details.values())
    result = {
        "status": "success" if total_errors == 0 else "errors_found",
        "total_errors": total_errors,
        "error_summary": {},
        "total_formulas": total_formulas,
    }
    for error, locations in details.items():
        if not locations:
            continue
        entry = {
            "count": len(locations),
            "locations": locations[:MAX_LOCATIONS],
        }
        if len(locations) > MAX_LOCATIONS:
            entry["locations_truncated"] = len(locations) - MAX_LOCATIONS
        result["error_summary"][error] = entry
    if kept:
        result["not_computed"] = {
            "count": len(kept),
            "locations": kept[:MAX_LOCATIONS],
        }
        if len(kept) > MAX_LOCATIONS:
            result["not_computed"]["locations_truncated"] = len(kept) - MAX_LOCATIONS
    return result


def prepare_profile(profile_dir, timeout):
    url = profile_dir.as_uri()
    try:
        run_soffice(
            ["--headless", "--terminate_after_init", f"-env:UserInstallation={url}"],
            capture_output=True,
            timeout=timeout,
        )
    except FileNotFoundError:
        return None, "soffice not found on PATH; LibreOffice is required to recalculate"
    except subprocess.TimeoutExpired:
        return None, "LibreOffice timed out creating its profile; formulas were NOT recalculated"

    macro_dir = profile_dir / "user" / "basic" / "Standard"
    if not macro_dir.exists():
        return None, "LibreOffice did not create a usable profile; formulas were NOT recalculated"
    try:
        macro = macro_dir / "Module1.xba"
        macro.unlink(missing_ok=True)
        macro.write_text(RECALC_MACRO, encoding="utf-8")
    except OSError as error:
        return None, f"Could not install the recalculation macro: {error}"
    return url, None


def recalc(filename, timeout=30):
    path = Path(filename)
    if not path.exists():
        return {"error": f"File {filename} does not exist"}
    abs_path = os.path.realpath(filename)
    if not zipfile.is_zipfile(abs_path):
        return {"error": f"{filename} is not an .xlsx or .xlsm workbook; recalc.py cannot read it"}
    with zipfile.ZipFile(abs_path) as check_zip:
        names = check_zip.namelist()
    if not names or "xl/workbook.xml" not in names:
        return {"error": f"{filename} is not an .xlsx or .xlsm workbook; recalc.py cannot read it"}
    if not (os.access(abs_path, os.W_OK) and os.access(os.path.dirname(abs_path), os.W_OK)):
        return {"error": f"{filename} or its folder is not writable; recalc.py needs to write to both"}

    try:
        with zipfile.ZipFile(abs_path) as archive:
            _formulas, formula_count = formula_cells(archive)
    except (KeyError, zipfile.BadZipFile, ET.ParseError) as error:
        return {"error": f"{filename} is not a readable workbook: {error}"}

    if formula_count == 0:
        try:
            details, kept = scan_errors(abs_path, {})
        except Exception as error:
            return {"error": str(error)}
        return report(filename, details, 0, kept)

    with tempfile.TemporaryDirectory(prefix="recalc-lo-", ignore_cleanup_errors=True) as work:
        copy_dir = Path(work) / "copy"
        copy_dir.mkdir()
        copy = copy_dir / os.path.basename(abs_path)
        profile_dir = Path(work) / "profile"
        profile_dir.mkdir()
        try:
            shutil.copyfile(abs_path, copy)
        except OSError as error:
            return {"error": f"Could not copy {filename} for LibreOffice to work on: {error}"}

        started = time.monotonic()
        profile_url, error = prepare_profile(profile_dir, timeout)
        if error:
            return {"error": error}
        remaining = max(5, int(timeout - (time.monotonic() - started)))
        before = (copy.stat().st_mtime_ns, copy.stat().st_size)
        command = [
            "soffice",
            "--headless",
            "--norestore",
            f"-env:UserInstallation={profile_url}",
            "vnd.sun.star.script:Standard.Module1.RecalculateAndSave?language=Basic&location=application",
            str(copy),
        ]
        if os.name == "posix" and shutil.which("timeout"):
            command = ["timeout", str(remaining)] + command
        timed_out = (
            f"LibreOffice timed out after {timeout}s; formulas were NOT recalculated. "
            "Re-run with a longer timeout."
        )
        try:
            result = subprocess.run(
                command, capture_output=True, text=True, env=get_soffice_env(), timeout=remaining + 15
            )
        except subprocess.TimeoutExpired:
            return {"error": timed_out}
        except FileNotFoundError:
            return {"error": "soffice not found on PATH; LibreOffice is required to recalculate"}
        if result.returncode == 124:
            return {"error": timed_out}
        if result.returncode != 0:
            detail = (result.stderr or "").strip() or f"soffice exited {result.returncode}"
            return {"error": f"LibreOffice failed to recalculate: {detail}"}
        if (copy.stat().st_mtime_ns, copy.stat().st_size) == before:
            return {
                "error": "LibreOffice exited cleanly but never rewrote its copy of the file, so nothing was recalculated. Run it again; if the same happens, LibreOffice is not running the recalculation macro on this machine."
            }

        try:
            missing_by_sheet = write_cached_values(abs_path, copy)
            details, kept = scan_errors(abs_path, missing_by_sheet)
        except Exception as error:
            return {"error": f"Could not write the new values into {filename}, which is unchanged: {error}"}
        return report(filename, details, formula_count, kept)


def main():
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    args = sys.argv[1:]
    if not args or any(arg.startswith("-") for arg in args):
        print("Usage: python recalc.py <excel_file> [timeout_seconds]")
        print("Recalculates formulas with LibreOffice and writes only the cached values back.")
        print("Prints JSON with status, total_errors, total_formulas, error_summary and not_computed.")
        sys.exit(1)
    filename = args[0]
    try:
        timeout = int(args[1]) if len(args) > 1 else 30
    except ValueError:
        print(json.dumps({"error": f"timeout must be an integer number of seconds, got {args[1]!r}"}, indent=2))
        sys.exit(1)
    result = recalc(filename, timeout)
    print(json.dumps(result, indent=2))
    sys.exit(1 if "error" in result else 0)


if __name__ == "__main__":
    main()
