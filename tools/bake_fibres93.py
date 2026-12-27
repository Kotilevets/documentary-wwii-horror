"""Bake smooth strand masks for the layered locks. No source artwork needed.

Run with Python, NumPy and Pillow. Columns within each row are independent
grooms. Linear channels: pigment modulation, transverse normal, coverage.
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets/textures/cast/fibres93.png"
W, H = 256, 512
PAD = 9


def ease(low, high, u):
    v = np.clip((u-low)/(high-low), 0, 1)
    return v*v*(3-2*v)


def grow(tile):
    family = tile//8
    rng = np.random.default_rng(8149+tile*317)
    count = [162, 94, 39, 12][family]
    y = (np.arange(H, dtype=np.float32)-PAD)/(H-1-2*PAD)
    u = np.clip(y, 0, 1)
    x = np.arange(W, dtype=np.float32)
    value = np.zeros((H, W), np.float32)
    slope = np.zeros_like(value)
    mask = np.zeros_like(value)
    for k in range(count):
        # Bundles split and drift into smaller groups. The outer fibres
        # leave the lock earlier. V alternates are handled on the mesh.
        group = k%7
        axis = (group-3)*.204
        start = np.clip(axis+rng.normal()*.126,-.86,.86)
        phase = group*2.7+tile*.48
        t = 4*u+phase
        curl = .071*np.sin(t)+.032*np.cos(1.82*t+1.2)
        bend = (.14+.043*family)*rng.normal()
        core = start*(.86+.11*np.sin(t*1.3))+curl+.11*u*rng.normal()
        core += bend*4*u*(1-u)+.015*np.sin(14*u+phase+2.7*rng.random())
        core = np.tanh(core*1.12)
        path = (W-1)/2+(W/2-PAD-1)*core
        radius = rng.uniform(.73,1.56)*[1.16,1.04,1.57,2.38][family]
        end = np.clip(1.-.19*abs(start)-.148*rng.random()+rng.normal()*.069,.42,1.04)
        if k%11 == 0:
            end = 1.03
        radius = radius*(.48+.52*ease(0,.14,u))*(1.-ease(end-.18,end,u))
        rel = x[None,:]-path[:,None]
        coverage = np.clip(radius[:,None]+.48-abs(rel),0,1)*ease(.0,.53,radius[:,None])
        coverage *= (ease(-.02,.04,y)*(1.-ease(.987,1.012,y)))[:,None]
        pigment = np.clip(rng.normal(.49,.111)+(.18 if k%31==1 else 0.),.21,.86)
        tint = pigment+.046*np.sin(5.5*u+phase)
        direction = np.clip(rel/np.maximum(radius[:,None],.43),-1.,1.)
        value += coverage*(tint[:,None]-value)
        slope += coverage*(.5+.416*direction-slope)
        mask += coverage*(1.-mask)
    # Store premultiplied components for mip-correct filtering. The
    # transparent border stays empty even in the outermost curls.
    result = np.stack([value,slope,mask],axis=-1)
    assert np.isfinite(result).all() and np.max(mask[:,:PAD])==0.
    return np.uint8(np.rint(255*np.clip(result,0,1)))


if __name__ == "__main__":
    atlas = np.vstack([np.hstack([grow(8*j+i) for i in range(8)]) for j in range(4)])
    Image.fromarray(atlas).save(OUT, compress_level=6)
    print(OUT.name, atlas.shape, "mean coverage",
          [round(float(t[:,:,2].mean()/255),3) for t in np.vsplit(atlas,4)])
