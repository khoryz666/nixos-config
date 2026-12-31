#!/usr/bin/env python3
"""PreToolUse hook for Antigravity (`agy`) enforcing shared agents/policy.json rules.

INTENT: every answer carries a decision. agy builds have treated `{}` as a deny with an
empty reason, which blocked every harmless command. "allow" only means this guard has no
objection; agy's own permission checks still run after it.

This catches slips, not a determined agent: a script or `python -c` can still delete.
"""

from __future__ import annotations

import fnmatch
import json
import os
import re
import sys
from pathlib import Path

POLICY_PATH = Path(__file__).resolve().parent.parent / "policy.json"
# Also splits on ( ) { } and backticks, so subshells and $(...) are checked.
CHAIN_SPLIT = re.compile(r"[;\n|&(){}`]+")
FILE_TOOLS = ("read_file", "write_file", "edit_file")
ALLOW = {"decision": "allow"}


def _match_path(raw_path: str, pattern: str) -> bool:
    norm = os.path.expanduser(raw_path).replace("\\", "/")
    base = norm.rsplit("/", 1)[-1]
    if "/" not in pattern:
        return fnmatch.fnmatchcase(base, pattern)
    # Match `**/` prefixes even when the path starts right at the segment (e.g. `.ssh/id_rsa`).
    candidates = [pattern]
    if pattern.startswith("**/"):
        candidates.append(pattern[3:])
    return any(fnmatch.fnmatchcase(norm, c) for c in candidates)


def _match_shell(command: str, pattern: str) -> bool:
    for raw_seg in CHAIN_SPLIT.split(command):
        seg = " ".join(raw_seg.strip().split())
        if not seg:
            continue
        if fnmatch.fnmatchcase(seg, pattern):
            return True
        # As in OpenCode, a trailing " *" also matches the bare command.
        if pattern.endswith(" *") and fnmatch.fnmatchcase(seg, pattern[:-2]):
            return True
    return False


def evaluate(payload: dict, policy: dict) -> dict:
    perms = policy["permissions"]
    call = payload.get("toolCall") or {}
    name = call.get("name", "")
    args = call.get("args") or {}

    if name in FILE_TOOLS:
        target = args.get("Path") or args.get("AbsolutePath") or args.get("TargetFile") or ""
        if not target:
            # A renamed argument must not switch the guard off without a word.
            return {"decision": "ask", "reason": f"guard.py found no path in {name}"}
        rules = perms["files"]
        for pat in rules["deny"]:
            if _match_path(target, pat):
                return {"decision": "deny", "reason": f"Denied by agents/policy.json ({pat})"}
        if any(_match_path(target, pat) for pat in rules["allow"]):
            return ALLOW
        for pat in rules["ask"]:
            if _match_path(target, pat):
                return {"decision": "ask", "reason": f"Confirm {name} on sensitive file ({pat})"}

    if name == "run_command":
        for pat in perms["shell"]["ask"]:
            if _match_shell(args.get("CommandLine") or "", pat):
                return {"decision": "ask", "reason": f"Confirm command matching agents/policy.json ({pat})"}

    return ALLOW


def main() -> int:
    try:
        payload = json.load(sys.stdin)
        policy = json.loads(POLICY_PATH.read_text(encoding="utf-8"))
        result = evaluate(payload, policy)
    except Exception as err:
        # Ask, not deny or allow: a broken policy is visible but does not stop the work.
        print(f"guard.py: {err!r}", file=sys.stderr)
        result = {"decision": "ask", "reason": f"agents/hooks/guard.py failed: {err!r}"}
    json.dump(result, sys.stdout)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
