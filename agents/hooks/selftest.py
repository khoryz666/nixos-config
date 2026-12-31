#!/usr/bin/env python3
"""Self-test for agents/hooks/guard.py against agents/policy.json."""

from __future__ import annotations

import json
from pathlib import Path

from guard import POLICY_PATH, evaluate

policy = json.loads(POLICY_PATH.read_text(encoding="utf-8"))


def check(tool: str, args: dict, want: str | None) -> None:
    got = evaluate({"toolCall": {"name": tool, "args": args}}, policy)
    decision = got.get("decision")
    assert decision == want, f"{tool}({args}) -> {got!r}, expected decision={want!r}"


# Read deny rules
check("read_file", {"Path": "/home/hongye/.ssh/id_ed25519"}, "deny")
check("view_file", {"AbsolutePath": ".ssh/config"}, "deny")
check("read_file", {"Path": "/home/hongye/.config/gh/hosts.yml"}, "deny")
check("read_file", {"Path": "/home/hongye/.local/state/nixos-config/noctalia-key"}, "deny")

# Read ask rules
check("read_file", {"Path": "/proj/.env"}, "ask")
check("read_file", {"Path": "/proj/.env.local"}, "ask")
check("read_file", {"Path": "/proj/prod.env"}, "ask")

# Normal reads pass through without overriding agy's own permissions
check("read_file", {"Path": "/home/hongye/nixos-config/flake.nix"}, None)
check("read_file", {"Path": "/proj/env.sh"}, None)

# Shell ask rules (including chained commands and bare prefix)
check("run_command", {"CommandLine": "git push origin main"}, "ask")
check("run_command", {"CommandLine": "git push"}, "ask")
check("run_command", {"CommandLine": "git reset --hard HEAD~1"}, "ask")
check("run_command", {"CommandLine": "echo ok && rm -rf /tmp/demo"}, "ask")
check("run_command", {"CommandLine": "git status && nix flake check"}, None)

# Unrelated tools pass through
check("write_file", {"Path": "/proj/.env"}, None)

print("agents/hooks selftest ok")
