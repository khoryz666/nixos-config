"""Run LibreOffice headless with an isolated profile.

Usage from Python:
    from office.soffice import run_soffice
    result = run_soffice(["--headless", "--convert-to", "pdf", "deck.pptx"])

Usage from a shell:
    python office/soffice.py --headless --convert-to pdf deck.pptx
"""

from __future__ import annotations

import os
import subprocess
import sys
import tempfile
from pathlib import Path


def get_soffice_env():
    env = os.environ.copy()
    env["SAL_USE_VCLPLUGIN"] = "svp"
    return env


def run_soffice(args, **kwargs):
    args = [str(item) for item in args]
    profile = None
    if not any(item.startswith("-env:UserInstallation") for item in args):
        profile = tempfile.TemporaryDirectory(prefix="lo_profile_", ignore_cleanup_errors=True)
        args = [f"-env:UserInstallation={Path(profile.name).as_uri()}"] + args
    try:
        return subprocess.run(["soffice"] + args, env=get_soffice_env(), **kwargs)
    finally:
        if profile is not None:
            profile.cleanup()


if __name__ == "__main__":
    result = run_soffice(sys.argv[1:])
    sys.exit(result.returncode)
