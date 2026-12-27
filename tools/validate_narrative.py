"""Check the actual four long-walk books, including both branches of each decision."""
from __future__ import annotations

import json
from pathlib import Path
import re
import sys

ASSETS = Path(__file__).resolve().parents[1] / "assets"
# Decision counts are part of the save formats in game_state.gd and bookmark80.gd.
BOOKS = {"hamlet": ("way_voice", 10), "path78": ("path78_voice", 8),
         "approach79": ("approach79_voice", 9), "return80": ("return80_voice", 4)}
ITEMS = {"ball", "doll", "bucket", "plank", "clock", "cloth", "paper"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def unique_pairs(items):
    result = {}
    for key, value in items:
        require(key not in result, f"duplicate JSON key {key!r}")
        result[key] = value
    return result


def read(name, assets):
    return json.loads((assets / "data" / (name + ".json")).read_text(encoding="utf-8-sig"),
                      object_pairs_hook=unique_pairs)


def check_line(line, tag, sites, clips, levels, assets):
    require(isinstance(line.get("game"), str), f"{tag}: missing game field")
    for key in ("role", "prompt", "speech", "clip"):
        require(isinstance(line.get(key), str) and line[key].strip(), f"{tag}: empty {key}")
    place = line["place"]
    require(type(place) is int and 0 <= place < len(sites) and sites[place], f"{tag}: place {place}")
    clip = line["clip"]
    require(re.fullmatch(r"[a-z0-9_]+", clip) and clip not in clips, f"{tag}: bad or duplicate clip {clip}")
    clips.add(clip)
    wave = levels.get(clip)
    require(isinstance(wave, list) and len(wave) > 1 and
            all(type(v) in (int, float) and 0 <= v <= 100 for v in wave), f"{tag}: levels for {clip}")
    with (assets / "audio" / "sfx" / (clip + ".ogg")).open("rb") as stream:
        require(stream.read(4) == b"OggS", f"{tag}: missing OGG header for {clip}")
    if "options" in line:
        pair = line["options"]
        require(isinstance(pair, list) and len(pair) == 2 and
                all(isinstance(v, str) and v.strip() for v in pair) and pair[0] != pair[1],
                f"{tag}: two distinct replies expected")


def check_book(name, book, levels, assets=ASSETS):
    """Expand prefixes exactly as _resolved and _finish_step do, including return_walk."""
    clips = set()
    states = {""}
    count = 0
    stride = 2 if name == "return80" else 1
    require(len(book["episodes"]) == BOOKS[name][1], f"{name}: episode count changed, check saves")
    for leg, episode in enumerate(book["episodes"]):
        label = f"{name} episode {leg}"
        sites = book["sites"][episode["zone"]]
        require(len(sites) == 12 and type(episode["at"]) is int and 0 <= episode["at"] < 12,
                f"{label}: bad start or site table")
        source = book["sources"].get(episode["source"])
        require(isinstance(source, list) and len(source) >= 2 and source[0] and source[1],
                f"{label}: unknown reference {episode['source']}")
        for field in ("after", "note"):
            size = 4 if field == "after" and name == "return80" and leg == 0 else 2
            lines = episode[field]
            require(isinstance(lines, list) and len(lines) == size and
                    all(isinstance(s, str) and s.strip() for s in lines), f"{label}: invalid {field}")
        used = {episode["at"]}
        for index, step in enumerate(episode["steps"]):
            tag = f"{label} step {index}"
            count += 1
            require(("other" in step) == ("condition" in step), f"{tag}: unpaired condition")
            variants = [step]
            if "other" in step:
                variants.append(step["other"])
                require(not {"condition", "other"}.intersection(step["other"]), f"{tag}: nested branch")
            for i, line in enumerate(variants):
                check_line(line, tag + (" other" if i else ""), sites, clips, levels, assets)
                require(line["role"] in book["cast"] or line["role"] in ITEMS, f"{tag}: unknown role")
                used.add(line["place"])
                require(("choice" in line) == (stride == 2 and "options" in line),
                        f"{tag}: incorrect decision key")
            next_states = set()
            reached = set()
            for state in states:
                branch = 0
                if "condition" in step:
                    pos = step["condition"]
                    require(type(pos) is int and 0 <= pos < len(state), f"{tag}: decision {pos} not taken yet")
                    branch = int(state[pos])
                line = variants[branch]
                reached.add(branch)
                if "options" in line:
                    slot = line.get("choice", leg)
                    require(type(slot) is int and slot == len(state), f"{tag}: invalid decision slot {slot}")
                    next_states.update((state + "0", state + "1"))
                else:
                    next_states.add(state)
            require(len(reached) == len(variants), f"{tag}: unreachable alternative")
            states = next_states
        # _place_scrap reserves sites occupied on either branch before taking a modulus.
        require(len(used) < len(sites), f"{label}: no free site for the scrap")
        expected = stride * (leg + 1)
        require(len(states) == 2 ** expected and all(len(s) == expected for s in states),
                f"{label}: missing paths at episode end")
    require(clips == set(levels), f"{name}: orphaned audio levels {sorted(set(levels) - clips)}")
    return count, len(clips), len(states)


def main():
    for name, (voice, _) in BOOKS.items():
        try:
            steps, clips, paths = check_book(name, read(name, ASSETS), read(voice, ASSETS))
        except (OSError, KeyError, TypeError, ValueError, IndexError, AttributeError) as error:
            print(f"FAIL {name}: {error}", file=sys.stderr)
            return 1
        print(f"{name}: {steps} steps, {clips} clips, {paths} decision histories")
    return 0


if __name__ == "__main__":
    sys.exit(main())
