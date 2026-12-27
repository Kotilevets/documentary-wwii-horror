"""Offline lip cues for the walking chapters. Requires NumPy and FFmpeg.

python tools/bake_articulation83.py [path-to-ffmpeg]
Only the baked JSON ships in the game. Existing 20 Hz envelopes govern
voicing. These two spectral hints describe rounding and frication, not words.
"""
from pathlib import Path
import json
import subprocess
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "assets/data"
WINDOW = np.hanning(640)
HZ = np.fft.rfftfreq(len(WINDOW), 1 / 16000)


def bake(binary, name, envelope):
    sound = ROOT / "assets/audio/sfx" / (name + ".ogg")
    raw = subprocess.check_output([binary, "-v", "error", "-i", str(sound),
                                   "-ac", "1", "-ar", "16000", "-f", "f32le", "-"])
    samples = np.frombuffer(raw, dtype="<f4")
    if abs(len(samples) / 800 - len(envelope)) > 2:
        raise ValueError(f"{name} has a different duration")
    # Match the centre of each 50 ms voice block with a 40 ms Hann window.
    padded = np.pad(samples, (0, 1600))
    frames = padded[80 + np.arange(len(envelope))[:, None] * 800 + np.arange(640)]
    power = np.abs(np.fft.rfft(frames * WINDOW)) ** 2

    def energy(a, b):
        return np.sqrt(power[:, (HZ >= a) & (HZ < b)].sum(axis=1))

    low, middle, high = energy(270, 1100), energy(1100, 2850), energy(3400, 7500)
    quiet = .004 * max(1.e-6, np.max(low + middle + high))
    rounding = np.clip(np.log((low + quiet) / (middle + quiet)) * .69 - .52, -1, 1)
    hiss = np.clip(1.7 * high / (low + middle + high + quiet) - .09, 0, 1)
    # One ASCII letter per sample. Columns are spread to round, rows are
    # low to high frication. C is neutral, including the silent tail.
    width = np.rint(2 + 2 * rounding).astype(int)
    edge = np.rint(hiss * 4).astype(int)
    return "".join(chr(65 + w + 5 * e) if v >= 3 else "C"
                   for w, e, v in zip(width, edge, envelope))


if __name__ == "__main__":
    executable = sys.argv[1] if len(sys.argv) > 1 else "ffmpeg"
    cues = {}
    for route in ["way", "path78", "approach79", "return80"]:
        levels = json.loads((DATA / (route + "_voice.json")).read_text(encoding="utf-8"))
        for key, volume in levels.items():
            cues[key] = bake(executable, key, volume)
    (DATA / "articulation83.json").write_text(json.dumps(cues, indent=2) + "\n",
                                              encoding="utf-8", newline="\n")
    print(len(cues), "clips,", sum(map(len, cues.values())), "frames")
