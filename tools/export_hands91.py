"""Export one static three-map hand set per Cast member outside the game.

python tools/export_hands91.py ../dust/perf91/hands
Requires NumPy, Pillow and SciPy, plus the baked head and hand maps.
"""
import argparse
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

sys.dont_write_bytecode = True
from bake_hands91 import DEST, PAD, ROW, SCALE, SIZE, gate
from bake_heads91 import AGE, H, NAMES, OUT, ROOT, W

F = np.float32
BASE = np.array([185., 134., 109.], dtype=F)
KINDS = ("color", "normal", "material")


def neck_tone(name):
    # Front of the lower neck, within the cylinder and above the auxiliary tiles.
    with Image.open(OUT / f"{name}_color.png") as face:
        patch = face.crop((int(.43*W), int(.85*H), int(.57*W), int(.96*H)))
        return np.median(np.asarray(patch), axis=(0, 1)).astype(F)


def sample_chart(source, index, age, digit, dorsal, tone):
    """Match hand_maps91.gdshaderinc at each full-resolution texel centre."""
    h, w = source[0].shape[:2]
    width, mid, distal, tip = SCALE[digit]
    end = distal+1.36*tip if digit else tip
    length = end+.2*mid
    t = np.linspace(1., 0., h, dtype=F)[:, None]
    x = np.linspace(-1., 1., w, dtype=F)[None, :]
    y = length*t-.2*mid
    key = index+age*12.7+digit*.41
    du, dv = (np.array([.827, 1.34], dtype=F)*key % 1.)*2.-1.
    nail = F(0.)
    if digit:
        v = (y-distal)/tip
        envelope = gate(.08, .55, v)*gate(1.32, .89, v)*(1.-dorsal)
        if dorsal:
            distance = np.minimum(np.minimum(v-.394-.127*x*x, 1.10-.125*x*x-v)*tip,
                                  (.739-.28*(v-.78)**2-abs(x))*.5*width)
            nail = gate(-.18, .18, distance)
    else:
        envelope = 6.*t*(1.-t)
    warp = envelope*(1.-x*x)
    coordinates = np.stack(((1.-t-dv*warp/length)*(h-1), (.5+.5*x+du*warp/width)*(w-1)))
    fields = []
    for pixels in source:
        values = np.empty((h, w, 3), dtype=F)
        for k in range(3):
            map_coordinates(pixels[..., k], coordinates, output=values[..., k], order=1, mode="nearest")
        fields.append(values)
    rgb, normal, material = fields
    material /= 255.
    wear = material[..., 2]*(1.-nail)
    strength = .64+.29*age
    detail = strength*(1.+(age-.49)*wear)
    # Keep the cuticle and the lighter nail edge even on strongly tanned hands.
    rgb = BASE+(rgb-BASE)*detail[..., None]+tone*np.expand_dims(1.-.72*nail, -1)
    rgb *= (1.-.041*strength*age*wear)[..., None]
    normal -= 127.5
    normal[..., :2] *= strength
    normal *= 127.5/np.sqrt(np.sum(normal*normal, axis=2, keepdims=True))
    normal += 127.5
    material[..., 0] = 1.-(1.-material[..., 0])*(.55+.45*age)
    material[..., 1] += .071*age*wear*strength
    for field in (rgb, normal, material*255.):
        pixels = np.clip(np.rint(field), 0, 255).astype(np.uint8)
        yield np.pad(pixels, ((PAD, PAD), (PAD, PAD), (0, 0)), mode="edge")


def export(index, source, tones, destination):
    target = destination / NAMES[index]
    target.mkdir(parents=True, exist_ok=True)
    maps = [np.empty_like(img) for img in source]
    for dorsal in range(2):
        y = ROW*dorsal
        x = 0
        for digit in range(6):
            width = 256 if digit else 768
            region = [img[y+PAD:y+ROW-PAD, x+PAD:x+width-PAD] for img in source]
            result = sample_chart(region, index, AGE[index], digit, dorsal, tones[index])
            for atlas, chart in zip(maps, result):
                atlas[y:y+ROW, x:x+width] = chart
            x += width
        assert x == SIZE
    for kind, field in zip(KINDS, maps):
        Image.fromarray(field).save(target / (kind+".png"), compress_level=2)
    print(target.name, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    destination = parser.parse_args().destination.resolve()
    if destination == ROOT or ROOT in destination.parents:
        parser.error("Choose an output directory outside the Godot project.")
    source = []
    for kind in KINDS:
        with Image.open(DEST / f"hand_{kind}91.png") as image:
            assert image.size == (SIZE, SIZE) and image.mode == "RGB"
            source.append(np.asarray(image))
    tones = np.stack([neck_tone(name) for name in NAMES])
    tones = np.clip(.77*(tones-np.median(tones, axis=0)), -21., 21.)
    with ThreadPoolExecutor(max_workers=4) as pool:
        jobs = [pool.submit(export, i, source, tones, destination) for i in range(len(NAMES))]
        for job in jobs:
            job.result()


if __name__ == "__main__":
    main()
