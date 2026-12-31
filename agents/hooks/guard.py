#!/usr/bin/env python3
"""PreToolUse hook for Antigravity (`agy`) enforcing shared agents/policy.json rules."""

from __future__ import annotations

import fnmatch
import json
import os
import re
import sys
from pathlib import Path

POLICY_PATH = Path(__file__).resolve().parent.parent / "policy.json"
CHAIN_SPLIT = re.compile(r"\s*(?:&&|\|\||[;\n|])\s*")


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
        if pattern.endswith(" *") and seg == pattern[:-2]:
            return True
    return False


def evaluate(payload: dict, policy: dict) -> dict:
    perms = policy.get("permissions", {})
    call = payload.get("toolCall") or {}
    name = call.get("name", "")
    args = call.get("args") or {}

    if name in ("read_file", "view_file"):
        target = args.get("Path") or args.get("AbsolutePath") or args.get("path") or ""
        if not target:
            return {}
        read_rules = perms.get("read", {})
        for pat in read_rules.get("deny", []):
            if _match_path(target, pat):
                return {"decision": "deny", "reason": f"Denied by agents/policy.json ({pat})"}
        for pat in read_rules.get("ask", []):
            if _match_path(target, pat):
                return {"decision": "ask", "reason": f"Confirm reading sensitive file ({pat})"}
        return {}

    if name == "run_command":
        cmd = args.get("CommandLine") or args.get("command") or ""
        if not cmd:
            return {}
        for pat in perms.get("shell", {}).get("ask", []):
            if _match_shell(cmd, pat):
                return {"decision": "ask", "reason": f"Confirm command matching agents/policy.json ({pat})"}
        return {}

    return {}


def main() -> int:
    try:
        payload = json.load(sys.stdin)
        policy = json.loads(POLICY_PATH.read_text(encoding="utf-8"))
        result = evaluate(payload, policy)
    except Exception:
        result = {}
    json.dump(result, sys.stdout)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
