#!/usr/bin/env python3
"""Self-test for recalc.py XML patching and error reporting."""

from recalc import calls_a_function, patch_sheet, report, unsupported_formula

SHEET = '<worksheet><sheetData><row r="1"><c r="A1"><f>SUM(1,2)</f><v>0</v></c></row></sheetData></worksheet>'

missing = set()
patched = patch_sheet(SHEET, {"A1": ("n", "3")}, missing)
assert "<v>3</v>" in patched and "<v>0</v>" not in patched
assert "<f>SUM(1,2)</f>" in patched
assert not missing

patched = patch_sheet(SHEET, {"A1": ("str", "a&b")}, missing)
assert '<c r="A1" t="str"><f>SUM(1,2)</f><v>a&amp;b</v></c>' in patched

skipped = patch_sheet(SHEET, {"A1": ("n", "3")}, missing, skip={"A1"})
assert skipped == SHEET and "A1" in missing

assert calls_a_function('_xlfn.SUM(Table1[Col])') == ["SUM"]
assert unsupported_formula('A1', '_xlfn.stockhistory("A")')
assert not unsupported_formula('_xlfn.XLOOKUP("a",A1:A2,A1:A2)', '_xlfn.XLOOKUP("a",A1:A2,A1:A2)')
assert unsupported_formula("'[Book1.xlsx]Sheet1'!A1", "'[Book1.xlsx]Sheet1'!A1")
assert not unsupported_formula("SUM(Table1[Col])", "SUM(Table1[Col])")

result = report(
    "book.xlsx",
    {"#NAME?": ["Sheet!B1", "Sheet!A2"], "#DIV/0!": ["Sheet!C1"]},
    2,
    ["Sheet!A2"],
)
assert result["total_errors"] == 2
assert result["error_summary"]["#NAME?"]["locations"] == ["Sheet!B1"]
assert result["not_computed"]["locations"] == ["Sheet!A2"]

print("ok")
