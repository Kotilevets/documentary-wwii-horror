"""Verify the current checkout without touching the player's profile (Python 3.10+)."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))
import scene_map  # noqa: E402
from checks import common  # noqa: E402

ERRORS = re.compile(r"^(?:(?:SCRIPT |USER |SHADER )?ERROR:|FAIL(?:\s|$))|"
                    r"Parse Error:|Compile Error:|invalid UID|missing resource|"
                    r"ObjectDB instances (?:were )?leaked", re.I | re.M)
DEFAULT_SUITES = ["world82", "continuity81"]


def check_log(name: str, code, output: str, paths=None):
    """Require positive evidence for each step, even when Godot exits with zero."""
    output = output.replace("\r", "")
    messages = [line for line in output.splitlines() if ERRORS.search(line)]
    if code != 0 or messages:
        raise ValueError(f"{name}: exit {code}\n" + "\n".join((messages or output.splitlines()[-6:])[:8]))
    if name == "import":
        if "Godot Engine" not in output or "first_scan_filesystem" not in output:
            raise ValueError("import: no editor scan in the log")
        return "scanned"
    if paths is not None:
        saves = re.findall(r"^SAVES (\w+) \| positions [1-9]\d*$", output, re.M)
        if sorted(saves) != ["approach79", "hamlet", "path78", "return80"]:
            raise ValueError("incomplete save checks")
        packed = re.findall(r"^PACKED ROOM (\w+) \| active local shadows [0-4]$", output, re.M)
        if sorted(packed) != ["Barn", "IzbaA", "IzbaB", "OfficeScene"]:
            raise ValueError("incomplete packed room checks")
        scanned = re.findall(r"^SCENE (.+?) \| saved local shadows \d+$", output, re.M)
        rooms = re.findall(r"^ROOM (\w+) \| active local shadows (\d+)$", output, re.M)
        required = {"home", "neighbors", "night", "school"}
        result = re.findall(r"^INTEGRITY scenes=(\d+) rooms=(\d+) failures=(\d+)$", output, re.M)
        if not paths or scanned != paths or len(paths) != len(set(paths)):
            raise ValueError("incomplete or duplicated scene coverage")
        if (len(rooms) != len(required) or {key for key, _ in rooms} != required or
                any(int(value) > 4 for _, value in rooms) or
                result != [(str(len(paths)), str(len(required)), "0")]):
            raise ValueError("incomplete room coverage, shadow budget exceeded or no integrity summary")
        return f"{len(paths)} scenes, local shadow lights " + ", ".join(f"{k}={v}" for k, v in rooms)
    summaries = common.SUMMARY.findall(output)
    if len(summaries) != 1 or int(summaries[0][0]) <= 0 or int(summaries[0][1]) != 0:
        raise ValueError(f"{name}: expected one nonempty passing summary, got {summaries!r}")
    return common.scan(output)["summary"]


def check_tasks():
    board = json.loads((ROOT / "docs" / "feature_list.json").read_text(encoding="utf-8"))
    seen = set()
    for task in board["features"]:
        key = task["id"]
        if not key or key in seen or task["status"] not in {"todo", "active", "done", "blocked"}:
            raise ValueError(f"duplicate id or invalid task: {key}")
        seen.add(key)
        criteria = task["acceptance"]
        if (not task["title"] or not isinstance(criteria, list) or not criteria or
                not all(isinstance(item, str) and item.strip() for item in criteria)):
            raise ValueError(f"missing acceptance criteria: {key}")
    if not seen:
        raise ValueError("empty task list")


def verify(args):
    check_tasks()
    for filename, flags in [("scene_map.py", ["--check"]), ("validate_narrative.py", []),
                            ("checks/test_verify.py", [])]:
        subprocess.run([sys.executable, "-I", str(TOOLS / filename), *flags], check=True, cwd=ROOT)
    paths = scene_map.scene_paths()
    if not any(path.startswith("src/scenes/") for path in paths):
        raise ValueError("no gameplay scenes in the project")
    godot = common.godot_path(args.godot or os.environ.get("GODOT_PATH"))
    logs = Path(tempfile.mkdtemp(prefix="witness-verify-"))
    print(f"Godot: {godot}\nLogs: {logs}", flush=True)
    manifest = logs / "scenes.txt"
    manifest.write_text("\n".join(paths), encoding="utf-8", newline="\n")
    with tempfile.TemporaryDirectory(prefix="witness-profile-") as user:
        env = {key: user for key in ("APPDATA", "LOCALAPPDATA", "HOME", "XDG_DATA_HOME",
                                     "XDG_CONFIG_HOME", "XDG_CACHE_HOME")}
        def run(name, flags, limit, scenes=None):
            print(f"Running {name}...", flush=True)
            flags = ["--headless", "--path", ".", "--log-file", str(logs / (name + ".log")), *flags]
            code, output = common.run_godot(godot, flags, ROOT, limit, env=env)
            (logs / (name + ".txt")).write_text(output, encoding="utf-8")
            print("PASS", name, check_log(name, code, output, scenes), flush=True)

        if not args.no_import:
            run("import", ["--import"], 900)
        run("integrity", ["--script", "res://tests/scene_integrity.gd", "--", str(manifest)], 420, paths)
        run("route_save_io", ["--script", "res://tests/audit110_save_io.gd"], 120)
        run("ui_lifecycle", ["--script", "res://tests/audit112_ui.gd"], 120)
        run("qa114_ux", ["--script", "res://tests/audit114_ux.gd"], 180)
        for suite in dict.fromkeys(DEFAULT_SUITES + args.suite):
            if not re.fullmatch(r"[a-z0-9_]+", suite) or not (TOOLS / f"check_{suite}.tscn").is_file():
                raise ValueError(f"unknown suite: {suite!r}")
            run("check_" + suite, ["--max-fps", "90", f"res://tools/check_{suite}.tscn"], 1800)
    print("VERIFY PASSED")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", help="Godot executable, otherwise GODOT_PATH / GODOT / PATH / WinGet")
    parser.add_argument("--no-import", action="store_true", help="already imported in this workspace")
    parser.add_argument("--suite", action="append", default=[], help="extra check_NAME.tscn, e.g. --suite socket93")
    args = parser.parse_args()
    try:
        verify(args)
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError) as err:
        print(f"VERIFY FAILED: {err}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
