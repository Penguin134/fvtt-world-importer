"""Shared workspace and path resolution helper for `fvtt-world-importer` tests.

Works out of the box when this repository is checked out under `<fuvtt-forge>/mods/fvtt-world-importer/`,
and also supports standalone checkouts via the `FUVTT_FORGE_ROOT` environment variable.
"""

from __future__ import annotations

import os
from pathlib import Path
import shutil
import sys


TESTS_DIR = Path(__file__).resolve().parent
MOD_DIR = TESTS_DIR.parent
MOD_COPY_IGNORE = shutil.ignore_patterns(".git", "__pycache__", "tests", "docs", "*.pyc", "*.pyo")


def resolve_forge_root() -> Path:
    """Locate the parent `fuvtt-forge` workspace root containing `shared/tools/fuvtt_devtools`."""
    env_root = os.environ.get("FUVTT_FORGE_ROOT", "").strip()
    if env_root:
        candidate = Path(env_root).expanduser().resolve()
        if (candidate / "shared" / "tools" / "fuvtt_devtools").is_dir():
            return candidate
    for ancestor in MOD_DIR.parents:
        if (ancestor / "shared" / "tools" / "fuvtt_devtools").is_dir():
            return ancestor
    raise RuntimeError(
        "Unable to locate fuvtt-forge workspace root (`shared/tools/fuvtt_devtools`). "
        "Place `fvtt-world-importer` under `<fuvtt-forge>/mods/` or set `FUVTT_FORGE_ROOT`."
    )


WORKSPACE_ROOT = resolve_forge_root()
TOOLS_DIR = WORKSPACE_ROOT / "shared" / "tools"
SDK_DIR = WORKSPACE_ROOT / "shared" / "sdk" / "fu_sdk"


def ensure_sys_path() -> None:
    """Ensure both `mods/fvtt-world-importer/tests/` and `fuvtt-forge/shared/tools/` are importable."""
    for entry in (str(TESTS_DIR), str(TOOLS_DIR)):
        if entry not in sys.path:
            sys.path.insert(0, entry)
