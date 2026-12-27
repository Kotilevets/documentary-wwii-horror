"""Bake 360 degree cast skins, tangent normals and roughness. Run from game4.

python tools/bake_heads91.py [mother ...]  # no names = all
Requires numpy, scipy and Pillow. No network or external art. Coordinate
contract with head_maps91.gdshaderinc is described in docs/HEAD_MAPS_91.md.
"""
import ast
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets/textures/cast"
OUT = ASSETS / "heads91"
S = (ROOT / "src/rendering/portrait.gd").read_text(encoding="utf-8")
NAMES = re.search(r"enum Cast \{([^}]*)\}", S)[1].lower().replace("\n", "").replace("\t", "").replace(" ", "").split(",")
AGE = ast.literal_eval(re.search(r"const AGE87 := ([^\n]*)", S)[1])
LAND = ast.literal_eval(re.search(r"const LANDMARKS := (\[.*?\n\])", S, re.S)[1])
# Base strand in sRGB, greying, stubble and recession at the temples.
GROOM = [
    (65,48,40,.04,0,1), (102,75,54,.07,0,2), (103,85,72,.80,0,7),
    (118,85,58,0,0,-1), (80,57,43,0,0,-2), (108,80,54,.01,0,1),
    (65,47,38,.09,.91,6), (72,58,49,.46,.74,12), (57,42,37,0,.4,4),
    (75,53,43,.02,0,1), (69,53,43,.12,0,4), (91,74,63,.68,0,9),
    (115,80,55,0,0,-3), (80,57,42,0,0,-1), (103,77,51,0,0,-2),
    (66,46,37,.11,.68,7), (63,47,36,.05,.79,5), (86,69,55,.63,.61,10),
]
W, H, D = 1536, 768, 384
F = np.float32
sin, cos = np.sin, np.cos


def smooth(a, b, x):
    u = np.clip((x-a)/(b-a), 0, 1)
    return u*u*(3-2*u)


def bell(x):
    return np.exp(-x*x)


def mix(a, b, factor):
    return a + (b-a)*factor[..., None]


def grid(h, w):
    return np.meshgrid((np.arange(w, dtype=F)+.5)/w, (np.arange(h, dtype=F)+.5)/h)


def noise(rng, shape, spacing):
    # Periodic cubic fields. Pixel centres are continuous across the rear seam.
    if spacing == 1:
        return rng.standard_normal(shape, dtype=F)
    size = tuple(max(3, round(n/spacing)) for n in shape)
    raw = rng.standard_normal(size, dtype=F)
    return zoom(raw, np.divide(shape, size), grid_mode=True, mode="grid-wrap")


def material(rgb, height, rough, wrap_y=False):
    # Perturbation components along increasing U,V. Shaders use the actual
    # atlas axes (including V down) on either side of a mirrored surface.
    du = (np.roll(height, 1, 1)-np.roll(height, -1, 1))*.5
    dv = (np.roll(height, 1, 0)-np.roll(height, -1, 0))*.5
    if not wrap_y:
        dv[[0,-1]] = 0
    norm = 127.5/np.sqrt(1+du*du+dv*dv)
    surface = np.stack([127.5+du*norm, 127.5+dv*norm, np.clip(rough,.26,.93)*255], -1)
    return [np.rint(np.clip(i,0,255)).astype("uint8") for i in [rgb,surface]]


class Skin:
    def __init__(self, i):
        self.rng = np.random.default_rng(90731+137*i)
        self.age = AGE[i]
        self.hair = np.array(GROOM[i][:3], F)
        self.grey, self.beard, self.recede = GROOM[i][3:]
        self.part = -1 if i in (0,4,6,9,10,14,16) else 1
        self.landmarks = LAND[i]
        sheet = "portraits83" if i < 9 else "return83"
        with Image.open(ASSETS / (sheet+".png")) as tex:
            self.tex = np.asarray(tex.convert("RGB"), dtype=F)
        x,y = LAND[i][:2]
        # Robust colour samples on forehead and both cheeks. Keep studio
        # shadows out of the ear and neck, retain the individual's hue.
        def sample(dx, dy):
            block = self.tex[y+dy-12:y+dy+13,x+dx-12:x+dx+13]
            return np.median(block, axis=(0,1))
        self.base = .38*sample(0,-55) + .31*(sample(83,49)+sample(-83,49))
        self.base = self.base*np.array([1.019,.992,.943],F)
        self.rose = np.array([4.,-8.,-6.],F)
        self.tan = np.array([1.,.92,.76],F)
        self.phase = self.rng.uniform(-3.,3.)

    def tissue(self, shape, micro=False):
        n = lambda s: noise(self.rng, shape, s)
        scale = 2 if micro else 1
        fine, mid, stain = n(1), n(scale*5), n(scale*22)
        low = n(69)
        speck = smooth(1.37,2.52,n(2*scale)+.33*stain)
        pore = smooth(.92,2.4,n(2) if micro else fine)
        # Broken, branching capillaries. A warmer bed shows through thin areas.
        vein = bell((stain+.19*mid+.04*fine)*7)*smooth(.12,1.4,low)
        matter = (1.25*fine+1.93*mid+2.55*stain+2.9*low -
                  speck*(6+21*self.age)-3.4*pore)
        rgb = self.base + self.tan*matter[...,None]
        rgb += self.rose*(.31*stain+.18*low+.75*vein)[...,None]
        height = fine*.027 + mid*.09 - pore*(.16+.084*self.age) + stain*.086
        rough = .59+.072*self.age+.019*fine+.031*mid-.036*low+.047*pore
        return rgb, height, rough

    def roots(self, a, y):
        # Distinct swept forelock, parietal arch, a taper in front of each
        # ear and a broken edge at the nape, all defined on a periodic field.
        f = cos(a)
        t = abs(a)
        line = -58+22*smooth(2.94,1.95,t)+51*smooth(1.98,1.57,t)
        line += 27*bell((t-1.55)/.25) - (22+17*self.beard)*bell((t-1.22)/.105)
        line += 66*smooth(1.27,.64,t) + 10*bell((t-.8)/.22)
        line += self.recede*(.6+1.3*bell((t-.65)/.35))
        line += 3*sin(5*a+self.phase)+2.4*sin(11*a+.38)+1.2*sin(17*a)
        line += 2.3*noise(self.rng, y.shape, 19)+.82*noise(self.rng, y.shape, 5)
        return y-line

    def comb(self, a, y, crown=None):
        # Advect four bands of irregular filaments along swept locks. A
        # crown chart replaces polar fan distortion around the whorl.
        if crown is None:
            v = y/91.
            flow = a+self.part*.22*sin(1.6*v+.5*sin(a))+.032*sin(6*a+3*v+self.phase)
            flow += .006*sin(21*a+6*v)+.0023*sin(43*a+11*v)
        else:
            x,z = crown
            x, z = x-16*self.part, z-30
            r = np.hypot(x,z)
            flow = np.arctan2(x,-z)+self.part*.68*np.log1p(r*.091)
            v = r/74
            flow += .026*sin(9*flow+3*v)+.003*sin(33*flow-7*v)
        grain = noise(self.rng,y.shape,1)
        flow += .00092*grain+.0032*noise(self.rng,y.shape,22)
        def band(freq):
            strip = self.rng.standard_normal(freq,dtype=F)
            return map_coordinates(strip, [flow*(freq/(2*np.pi))], mode="grid-wrap", order=1)
        bundle, wisp, thread = band(58), band(355), band(1240)
        sheen = .104*bundle+.086*wisp+.098*thread+.045*grain+.036*noise(self.rng,y.shape,12)
        grey = np.clip(self.grey*(.82+.21*wisp+.14*thread+.14*bundle),0,1)
        rgb = mix(self.hair,np.array([179,170,155],F),grey)*(1+sheen[...,None])
        return rgb, .29*bundle+.19*wisp+.18*thread+.064*grain, .54+.054*wisp+.042*thread

    def ear(self):
        u,v = grid(D,D)
        x,y = (u-.5)*2.46,(.5-v)*2.46
        rgb, ht, rough = self.tissue(x.shape)
        r = np.hypot(x,y)
        fold = bell((r-.855)/.098)
        hollow = bell((r-.58)/.129)+1.7*bell(r/.37)
        lobe = bell((y+.76)/.29)*bell(x/.61)
        fork = bell((x-.1+.27*cos(5*y))/.115)*bell((y-.24)/.42)
        veins = bell((r-.71-.041*sin(13*x+5*y))/.022)*smooth(.08,.51,y)
        rgb += self.rose*(.87+.37*fold+.61*lobe+.52*hollow+.81*veins)[...,None]
        rgb += (8*fold-19*hollow+5*lobe+3*fork)[...,None]
        return material(rgb, ht+1.36*fold-.87*hollow+.58*fork, rough-.049*fold)

    def cylinder(self):
        u,v = grid(H,W)
        a,y = (.5-u)*(2*np.pi), 140-304*v
        f = cos(a)
        rgb, ht, rough = self.tissue(a.shape)
        # Equivalent silhouette for baking the front preview. The animated
        # centre is sampled directly from the source sheet in living_skin.
        rx = np.interp(y,[-96,-76,-46,-6,25,76,108],[55,68,80,90,98,99,81]).astype(F)
        rz = np.interp(y,[-96,-76,-46,-6,25,76,108],[80,104,109,112,107,105,87]).astype(F)
        x = sin(a)*rx*rz/np.hypot(f*rx,sin(a)*rz)
        xx = abs(x)
        cheeks = bell((xx-56)/29)*bell((y+1)/28)*smooth(.13,.74,f)
        neck = smooth(-51,-104,y)
        folds = np.zeros_like(y)
        for offset in (-93,-113,-132,-140):
            d = y-offset+3*sin(3*a+self.phase)+3.7*cos(2*a)+.52*noise(self.rng,a.shape,28)
            folds += (bell(d/1.12)-.39*bell((d-1.6)/1.4))*(.8+.2*sin(a*7+.02*offset))
        tendon = bell((abs(a)-1.17-(y+81)*.007)/.19)*neck
        jaw = bell((y+85+10*f)/13)*smooth(-.56,.86,f)
        ear_root = bell((abs(a)-1.63)/.27)*bell((y+2)/39)
        rgb += self.rose*(.82*cheeks+.51*ear_root+.37*neck)[...,None]
        rgb += (6*tendon-16*jaw-5*neck-8*ear_root-(5.+10*self.age)*folds)[...,None]
        ht += .76*tendon-(.21+.53*self.age)*folds
        rough += .03*neck-.06*cheeks-.095*bell(x/23)*smooth(.78,1,f)*bell(y/52)
        stubble = self.beard*smooth(-.21,.45,f)*smooth(-100,-63,y)
        stubble *= smooth(6,-39,y+36*bell((xx-42)/24))
        bristle = smooth(1.,2.5,noise(self.rng,x.shape,1))
        bristle = gaussian_filter(bristle,(1.05,.41),mode="wrap")
        rgb -= (stubble*(13+94*bristle))[...,None]
        ht += stubble*bristle*.82
        # Reproject the same landmarks and lens as skin83. Do not copy
        # background pixels or bridge neighbouring cells at the temples.
        cx,ey,span,ny,ly,cy,mw = self.landmarks
        mouth = smooth(46,20,xx)*smooth(25,6,abs(y+42))
        px = cx-x*((span/42+.26*smooth(42,85,xx))*(1-mouth)+(mw/29)*mouth)
        py = np.interp(y,[-88,-42,-15.6,26.4,110],[cy,ly,ny,ey,ey-162]).astype(F)
        face = np.stack([map_coordinates(c,[py,px],order=1) for c in self.tex.transpose(2,0,1)],-1)
        face *= np.array([1.019,.992,.943],F)
        edge = smooth(.40,.81,f)*smooth(86,57,xx)*smooth(-89,-65,y)*smooth(91,67,y)
        rgb = mix(rgb,face,edge)
        luma = face[...,1]
        emboss = np.clip(luma-gaussian_filter(luma,2.1),-19,19)
        ht += emboss*.009*edge
        rough -= .0017*emboss*edge
        hair, ridges, gloss = self.comb(a,y)
        d = self.roots(a,y)
        coverage = smooth(-4.2,5.6,d+ridges*4.1)
        rgb = mix(rgb,hair,coverage)
        ht += coverage*(ridges-ht)
        rough += coverage*(gloss-rough)
        return material(rgb,ht,rough)

    def bake(self, name):
        u,v = grid(D,D)
        x,z = (u-.5)*224, (v-.5)*224
        top = material(*self.comb(None,x,(x,z)))
        micro = material(*self.tissue(x.shape,True),wrap_y=True)
        for kind,body,*tiles in zip(("color","surface"),self.cylinder(),self.ear(),self.ear(),top,micro):
            result = np.vstack([body,np.hstack(tiles)])
            assert result.shape == (H+D,W,3)
            Image.fromarray(result).save(OUT / f"{name}_{kind}.png", compress_level=4)


def run(name):
    Skin(NAMES.index(name)).bake(name)
    print("Baked",name,flush=True)


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    OUT.mkdir(exist_ok=True)
    jobs = sys.argv[1:] or NAMES
    with ProcessPoolExecutor(max_workers=2) as pool:
        list(pool.map(run,jobs))
