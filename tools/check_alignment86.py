"""Check timing against the same acoustic cache used to build the tracks.

python tools/check_alignment86.py path/to/vocab.json path/to/cache [path/to/performance84.json]
"""
import json
from pathlib import Path
import re
import sys
import numpy as np
from align_speech85 import align_ctc, DATA, scripts
from syllables86 import VOWELS, STRESS, EDITS


def read(file):
    return json.loads(Path(file).read_text(encoding="utf-8"))


def check(vocab, cache, tracks):
    lines = scripts()
    if lines.keys() != tracks.keys() or lines.keys() != STRESS.keys() or EDITS.keys() - lines.keys():
        raise ValueError("Check script, stress, manual edits and track identifiers")
    count = 0
    issues = []
    for key, text in sorted(lines.items()):
        with np.load(cache/(key+".npz")) as data:
            phones = align_ctc(data["logits"], text, vocab)
            amp = np.linalg.norm(data["bands"], axis=1)
        level = amp / max(.01, np.percentile(amp, 93))
        shapes, energy, jaw = tracks[key]
        if len(amp) != len(jaw) or len(energy) != len(jaw) or len(shapes) != len(jaw):
            raise ValueError(key + ": duration mismatch")
        heights = [int(ch, 16) for ch in jaw]
        for ch, t in phones:
            if ch not in VOWELS:
                continue
            count += 1
            if max(heights[max(0,t-3):t+5]) <= 2:
                issues.append((key,t,"weak vowel",ch))
            if shapes[t] in "123" and ch in "аоуяёэюи":
                issues.append((key,t,"labial at vowel peak",ch))
        for gap in re.finditer(r"0{5,}", shapes):
            start, end = gap.span()
            if np.count_nonzero(level[start:end] > .28) >= 4:
                issues.append((key,start,"rest on loud speech",end))
    for key,t,problem,detail in issues:
        print(f"{key} {t*.01:.2f} {problem} {detail}")
    print(len(lines), "recordings,", count, "vowel peaks,", len(issues), "flags")
    return int(bool(issues))


if __name__ == "__main__":
    if len(sys.argv) not in (3,4):
        raise SystemExit(__doc__)
    source = sys.argv[3] if len(sys.argv) > 3 else DATA/"performance84.json"
    sys.exit(check(read(sys.argv[1]), Path(sys.argv[2]), read(source)))
