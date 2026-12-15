#!/usr/bin/env python3
"""Summarise a folder of local playtest notes (session_*.jsonl).

The game writes these only after the player turns «Запись для автора» on,
and only under user://telemetry/. This script reads a copy of that folder.
It does not open a network connection.
"""
import json
import sys
from pathlib import Path


def main() -> None:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
    deaths = 0
    lost = 0
    scenes: list[tuple[str, int]] = []
    for path in sorted(root.glob("session_*.jsonl")):
        for line in path.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            ev = json.loads(line)
            kind = ev.get("e")
            if kind == "death":
                deaths += 1
            elif kind == "lost":
                lost += 1
            elif kind == "scene_time":
                scenes.append((str(ev.get("scene", "")), int(ev.get("sec", 0))))
    print(f"deaths {deaths}")
    print(f"lost {lost}")
    for name, sec in scenes:
        print(f"scene {name} {sec}")


if __name__ == "__main__":
    main()
