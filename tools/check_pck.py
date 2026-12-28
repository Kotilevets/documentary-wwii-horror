"""Check what went into an exported Godot pack (.pck, format 4).

Usage:  python -I tools/check_pck.py build/windows/game.pck [--list]

Reads the pack directory without Godot and checks two things:
  - everything the game loads by path at run time is inside (JSON data,
    baked sound placeholders, materials, textures);
  - nothing that must stay out of the build is inside (tests, tools, docs,
    shots, references, test scenes, local music previews).
Prints a summary by folder; --list prints every path. Exit code = number
of problems.
"""
import collections
import configparser
import hashlib
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Folders that must not reach the player.
FORBIDDEN = ("tests/", "tools/", "docs/", "shots/", "assets/refs/",
             "src/scenes/test/", "build/", "music/", "assets/data/articulation83.json")


def read_pck(path: Path) -> list[str]:
    with path.open("rb") as f:
        if f.read(4) != b"GDPC":
            raise ValueError(f"{path}: not a Godot pack (no GDPC magic)")
        fmt, _major, _minor, _patch, flags = struct.unpack("<5I", f.read(20))
        if fmt < 3:
            raise ValueError(f"{path}: pack format {fmt} is not supported")
        if flags & 1:
            raise ValueError(f"{path}: the pack directory is encrypted")
        f.read(8)  # base offset of the files
        if fmt >= 3:
            (dir_offset,) = struct.unpack("<Q", f.read(8))
            f.seek(dir_offset)
        (count,) = struct.unpack("<I", f.read(4))
        paths = []
        for _ in range(count):
            (n,) = struct.unpack("<I", f.read(4))
            p = f.read(n).rstrip(b"\0").decode("utf-8")
            f.read(8 + 8 + 16 + 4)  # offset, size, md5, flags
            paths.append(p.removeprefix("res://"))
        return paths


def expected_files() -> list[str]:
    """Files loaded by path at run time; the pack must have each of them
    (text resources may be exported as `<path>.remap`)."""
    out = []
    for p in sorted((ROOT / "assets/data").rglob("*.json")):
        path = p.relative_to(ROOT).as_posix()
        if path not in FORBIDDEN:
            out.append(path)
    for folder, ext in (("assets/audio/placeholder", ".res"),
                        ("assets/materials", ".tres"),
                        ("assets/data/items", ".tres"),
                        ("assets/visuals", ".tscn")):
        for p in sorted((ROOT / folder).glob("*" + ext)):
            out.append(p.relative_to(ROOT).as_posix())
    # Imported sources become <path>.import and a compiled resource.
    for folder, pattern in (("assets/models", "*.glb"),
                            ("assets/textures/pbr", "*/*.png"),
                            ("assets/textures/archive", "*.png")):
        for path in sorted((ROOT / folder).glob(pattern)):
            out.append(path.relative_to(ROOT).as_posix() + ".import")
    # Both the remap and the imported resource are required. Check the
    # installed Ogg takes, leaving unrecorded sound bank slots optional.
    for folder, pattern, suffix in (("assets/models/dust", "*.glb", ".scn"),
                                    ("assets/textures/cast", "**/*.png", ".ctex"),
                                    ("assets/audio/sfx", "*.ogg", ".oggvorbisstr")):
        for path in sorted((ROOT / folder).glob(pattern)):
            source = path.relative_to(ROOT).as_posix()
            out.append(source + ".import")
            key = hashlib.md5(("res://" + source).encode("utf-8"), usedforsecurity=False).hexdigest()
            out.append(f".godot/imported/{path.name}-{key}{suffix}")
    return out


def score_resources() -> dict[str, str]:
    """Only allow remaps for the three scene tracks, never their private twins."""
    score = ROOT / "assets/audio/score"
    cfg = configparser.ConfigParser(interpolation=None)
    cfg.read(ROOT / "music/preview.cfg", encoding="utf-8")
    names = {cfg.get("tracks", key).strip('"') for key in ("menu", "dream", "dugout")}
    remaps = {}
    for path in sorted(score.rglob("*")):
        if path.suffix.lower() != ".mp3":
            continue
        if path.parent != score or path.name not in names:
            raise ValueError(f"Unrecognised score file: {path.name}")
        source = path.relative_to(ROOT).as_posix()
        # Godot keys imported streams by the full res:// path, not the basename.
        key = hashlib.md5(("res://" + source).encode("utf-8"), usedforsecurity=False).hexdigest()
        remaps[source + ".import"] = f".godot/imported/{path.name}-{key}.mp3str"
    return remaps


def forbidden_prefixes() -> tuple[str, ...]:
    """Catch imported copies too, including a pack audited on a clean clone."""
    config = configparser.ConfigParser(interpolation=None)
    config.read(ROOT / "music/preview.cfg", encoding="utf-8")
    names = {value.strip('"') for value in config["tracks"].values()} if "tracks" in config else set()
    names.update(path.name for path in (ROOT / "music").glob("*.mp3"))
    return FORBIDDEN + tuple(".godot/imported/" + name + "-" for name in names if name)


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    paths = read_pck(Path(sys.argv[1]))
    have = set(paths)
    problems = 0

    score = score_resources()
    for p in [*expected_files(), *score, *score.values()]:
        if p not in have and p + ".remap" not in have:
            print("MISSING  ", p)
            problems += 1
    forbidden = forbidden_prefixes()
    for p in paths:
        if p in score or p in score.values():
            continue
        if p.startswith(forbidden) or p.lower().endswith((".mp3", ".mp3.import", ".mp3str")):
            print("FORBIDDEN", p)
            problems += 1

    groups = collections.Counter(p.rsplit("/", 1)[0] if "/" in p else "."
                                 for p in paths)
    print(f"{len(paths)} files in the pack")
    for g, n in sorted(groups.items()):
        print(f"  {n:4d}  {g}")
    if "--list" in sys.argv:
        for p in paths:
            print(p)
    print("problems:", problems)
    return problems


if __name__ == "__main__":
    sys.exit(main())
