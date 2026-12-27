"""Approximate Russian lip timing from the existing recordings and scripts.
Offline only. Run python tools/bake_performance84.py [path-to-ffmpeg].
Requires numpy. No speech models or audio files are distributed by this tool.
"""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import json
import re
import subprocess
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "assets/data"
VOICE = ROOT / "assets/audio/sfx"
RATE = 40
FRAME = 16000 // RATE
N = 640
FREQ = np.fft.rfftfreq(N, 1 / 16000)
# Expected duration in frames per visible gesture. A stop with closed lips
# is acoustically different from a sustained nasal in the same position.
GROUPS = (" ", "пб", "м", "фв", "сзшжщцч", "тднлр", "аояэе", "ую", "иы", "кгхй")
DURATION = np.array([4.3, 2.45, 3.2, 2.9, 3.55, 2.62, 4., 4.1, 3.65, 2.55])
MAP = {ch: i for i, group in enumerate(GROUPS) for ch in group}
MAP["о"] = MAP["ё"] = 7


def lines(tree):
    if isinstance(tree, dict):
        if "clip" in tree:
            yield tree["clip"], tree.get("speech", tree.get("text", ""))
        for item in tree.values():
            yield from lines(item)
    elif isinstance(tree, list):
        for item in tree:
            yield from lines(item)


def scripts():
    records = {}
    for path in sorted(DATA.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        records.update(lines(data))
    for file, prefix in [("road_october", "road"), ("homecoming", "home"), ("act3/connection", "post")]:
        speech = json.loads((DATA / (file + ".json")).read_text(encoding="utf-8"))["speech"]
        for key, row in speech.items():
            name = prefix + "_" + key
            if (VOICE / (name + ".ogg")).is_file():
                records[name] = row[1]
    return records


def emissions(samples):
    count = int(np.ceil(len(samples) / FRAME))
    padded = np.pad(samples, (N // 2, N))
    frames = padded[np.arange(count)[:, None] * FRAME + np.arange(N)]
    power = np.abs(np.fft.rfft(frames * np.hanning(N))) ** 2

    def band(lo, hi):
        return np.sqrt(power[:, (FREQ >= lo) & (FREQ < hi)].sum(axis=1))

    low, vowel, bright, hiss = (band(85, 360), band(360, 1050), band(1050, 3300), band(3300, 7700))
    total = low + vowel + bright + hiss
    floor = max(1.e-7, .001 * np.percentile(total, 99))
    loud = np.clip(np.log1p(total / (15 * floor)) / 3.8, 0, 1)
    lo, mid, hi, sh = [part / (total + floor) for part in (low, vowel, bright, hiss)]
    voiced = loud * (1 - sh)
    gap = 1 - loud
    score = np.array([1.62 * gap - .35 * loud, gap + .25 * sh, lo + .48 * voiced,
                      .74 * sh + .29 * hi + .26 * lo, 1.66 * sh + .43 * hi,
                      .45 * loud + .43 * hi, .86 * voiced + .69 * mid,
                      .79 * voiced + .47 * lo + .54 * mid - .23 * hi,
                      .61 * voiced + .71 * hi + .31 * lo, .52 * hi + .39 * gap])
    return score, loud, sh


def align(text, score, loud, hiss):
    # Monotone duration-constrained path. Silence and vowel nuclei are
    # acoustic anchors. Punctuation supplies optional long pause states.
    text = re.sub(r"[.,!?…:;—]+", " ", text.lower().replace(" ", ""))
    states = np.array([0] + [MAP[ch] for ch in text.strip() if ch in MAP] + [0])
    count = len(loud)
    if count < len(states):
        raise ValueError(f"short recording: {text}")
    times = DURATION[states]
    times = times * count / times.sum()
    target = np.cumsum(times)
    costs = np.full(count + 1, 1.e9)
    costs[0] = 0
    history = []
    end = np.arange(count + 1)[:, None]
    for k, s in enumerate(states):
        average = times[k]
        length = np.arange(1, max(4, int(average * 2.8) + 2, 65 if s == 0 else 0))
        start = end - length
        previous = np.maximum(0, start)
        running = np.r_[0, np.cumsum(score[s])]
        block = costs[previous] + running[previous] - running[end]
        block += (.045 if s == 0 else .89) * ((length - average) / max(average, 2)) ** 2
        block += .12 * ((end - target[k]) / max(9., count * .064)) ** 2
        block[start < 0] = 1.e9
        best = np.argmin(block, axis=1)
        costs = block[np.arange(count + 1), best]
        history.append(length[best])
    labels = np.zeros(count, dtype=int)
    stop = count
    for s, row in zip(states[::-1], history[::-1]):
        start = stop - row[stop]
        labels[start:stop] = s
        stop = start
    assert stop == 0
    # Silence overrides the guessed consonant except for true bilabials.
    labels[(loud < .105) & (labels != 1)] = 0
    labels[(hiss > .54) & (loud > .32)] = 4
    # One row each for the gesture and the envelope of the same take.
    return ["".join(map(str, labels)), "".join("0123456789ABCDEF"[n] for n in np.rint(loud*15).astype(int))]


def process(pair):
    key, text = pair
    raw = subprocess.check_output([sys.argv[1] if len(sys.argv)>1 else "ffmpeg", "-v", "error",
                                   "-threads", "1", "-i", str(VOICE / (key+".ogg")),
                                   "-ac", "1", "-ar", "16000", "-f", "f32le", "-"])
    return key, align(text, *emissions(np.frombuffer(raw, dtype="<f4")))


if __name__ == "__main__":
    with ThreadPoolExecutor(max_workers=3) as pool:
        tracks = dict(pool.map(process, sorted(scripts().items())))
    dest = DATA / "performance84.json"
    dest.write_text(json.dumps(tracks, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(len(tracks), "clips,", sum(len(row[0]) for row in tracks.values()), "frames")
