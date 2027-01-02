#!/usr/bin/env python3
"""Self-test for agents/hooks/guard.py against agents/policy.json."""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from guard import POLICY_PATH

HERE = Path(__file__).resolve().parent
policy = json.loads(POLICY_PATH.read_text(encoding="utf-8"))


def run(stdin: str) -> dict:
    """Run the hook as agy does, so what is tested is what is printed."""
    done = subprocess.run([sys.executable, HERE / "guard.py"], input=stdin, capture_output=True, text=True)
    assert done.returncode == 0, done.stderr
    return json.loads(done.stdout)


def check(tool: str, args: dict, want: str) -> None:
    got = run(json.dumps({"toolCall": {"name": tool, "args": args}}))
    assert got.get("decision") == want, f"{tool}({args}) -> {got!r}, expected decision={want!r}"


# Secret files, for reading and for writing
for tool in ("read_file", "write_file", "edit_file"):
    check(tool, {"Path": "/home/hongye/.ssh/id_ed25519"}, "deny")
    check(tool, {"Path": ".ssh/config"}, "deny")
    check(tool, {"Path": "/home/hongye/.config/gh/hosts.yml"}, "deny")
    check(tool, {"Path": "/home/hongye/.local/state/nixos-config/noctalia-key"}, "deny")
    check(tool, {"Path": "/proj/.env"}, "ask")
    check(tool, {"Path": "/proj/.env.local"}, "ask")
    check(tool, {"Path": "/proj/prod.env"}, "ask")
    check(tool, {"Path": "/proj/.env.example"}, "allow")
    check(tool, {"Path": "/home/hongye/nixos-config/flake.nix"}, "allow")
    check(tool, {"Path": "/proj/env.sh"}, "allow")
    check(tool, {"Renamed": "/proj/.env"}, "ask")

# Commands that need a yes, however they are wrapped
for command in (
    "git push origin main",
    "git push",
    "git -C /proj push",
    "git reset --hard HEAD~1",
    "echo ok && rm -rf /tmp/demo",
    "rm -fr x",
    "rm --recursive --force x",
    "command rm -rf x",
    "sudo rm -rf x",
    "/bin/rm -rf x",
    "(rm -rf x)",
    "echo $(rm -rf x)",
    "sleep 1 & rm -rf x",
    "bash -c 'rm -rf x'",
    'bash -c "cd y && rm -rf x"',
    "find . -name x | xargs rm -rf",
    "cat ~/.ssh/id_ed25519",
    "cat .env",
    "grep KEY app/.env | head",
):
    check("run_command", {"CommandLine": command}, "ask")

# Everyday commands stay quiet
for command in ("git status && nix flake check", "ls", "rm notes.txt", "podman run --rm -it alpine", "git stash push", "npm run format", "cat .env.example", "node -e process.env.HOME"):
    check("run_command", {"CommandLine": command}, "allow")

check("search_web", {"query": "x"}, "allow")

# Broken input is visible, and never a silent pass
assert run("not json")["decision"] == "ask"

# INTENT: both harnesses handle the same policy. A new key or effect must be added to
# modules/agents.nix (OpenCode) and guard.py (agy) first, then here.
# external_directory is OpenCode's alone: agy keeps to the workspace by itself.
HANDLED = {"external_directory": {"default", "allow"}, "files": {"ask", "allow", "deny"}, "shell": {"ask"}}
assert {k: set(v) for k, v in policy["permissions"].items()} == HANDLED, "policy.json has a key one harness ignores"
nix = (HERE / "../../modules/agents.nix").read_text(encoding="utf-8")
for key, effects in HANDLED.items():
    for effect in effects:
        assert f"policy.permissions.{key}.{effect}" in nix or (
            f"policy.permissions.{key}.${{effect}}" in nix and f'"{effect}"' in nix
        ), f"agents.nix ignores {key}.{effect}"

print("agents/hooks selftest ok")
