#!/usr/bin/env python3
"""Self-test: counts, line output, file search, outline and noise skipping, with and without ripgrep."""

from __future__ import annotations

import os
import subprocess
import sys
import tempfile
from pathlib import Path

FIND = Path(__file__).with_name("find.py")


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "src").mkdir()
        (root / "tests").mkdir()
        (root / "node_modules").mkdir()
        (root / "src" / "a.py").write_text("def hello():\n    return 'needle'\n")
        (root / "src" / "many.py").write_text("needle\n" * 20)
        (root / "tests" / "test_a.py").write_text("needle\n")
        (root / "node_modules" / "x.js").write_text("needle\n")

        def run(*args: str, env: dict[str, str] | None = None) -> subprocess.CompletedProcess:
            full_env = {**os.environ, **(env or {})}
            return subprocess.run([sys.executable, str(FIND), *args], cwd=root,
                                  capture_output=True, text=True, env=full_env)

        for fallback in ("", "1"):
            env = {"LEAN_FIND_NO_RG": fallback} if fallback else {}
            counts = run("needle", env=env)
            assert counts.returncode == 0
            assert "21 matches in 2 files" in counts.stdout, counts.stdout
            assert "tests" not in counts.stdout and "node_modules" not in counts.stdout

            lines = run("needle", "src/a.py", env=env)
            assert lines.returncode == 0
            assert "src/a.py:2:    return 'needle'" in lines.stdout, lines.stdout

            with_tests = run("needle", "tests", "--tests", env=env)
            assert "tests/test_a.py:1:needle" in with_tests.stdout, with_tests.stdout

            files = run("--files", "*a*", "src", env=env)
            assert "src/a.py" in files.stdout, files.stdout

            outline = run("--outline", "src/a.py", env=env)
            assert "1: def hello():" in outline.stdout, outline.stdout

        empty = run("absent-token")
        assert empty.returncode == 1 and "0 matches" in empty.stdout, empty.stdout

    print("lean-search selftest ok")


if __name__ == "__main__":
    main()
