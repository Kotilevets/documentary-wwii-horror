"""Bake original face pigment and surface data for Godot. No input pictures.

Run from the project root: python tools/bake_faces95.py [dunya ...]
Requires numpy, scipy and Pillow. Local XYZ in millimetres, front is -Z,
+X runs rightwards in a texture, +Y upwards. See docs/FACES_95.md.
"""
import argparse
import ast
import re
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from zlib import crc32

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/textures/cast/faces95"
SRC = ROOT / "src/rendering"
F = np.float32
# Artist parameters. Values in the roster describe apparent age.
def profiles():
    portrait = (SRC / "portrait.gd").read_text(encoding="utf-8")
    names = re.search(r"enum Cast \{([^}]*)\}", portrait)[1].lower().split(",")
    ages = ast.literal_eval(re.search(r"const AGE87 := ([^\n]*)", portrait)[1])
    table = {"cast_"+n.strip(): a for n,a in zip(names, ages, strict=True)}
    table.update(kolya=.18, kolya_later=.68, lida=.08, lida_later=.66,
                 lida_brother=.07, lida_brother_later=.69, lida_mother=.40,
                 grandson=.07, courier=.18, commander=.68, pavel=.32,
                 camp_cook=.51, camp_nurse=.33, camp_radio=.18,
                 gatehouse_neighbor=.32, refuge_mother=.40, refuge_daughter=.08,
                 home_neighbor=.36, investigator=.53,
                 hamlet_child=.08, dunya=.08, nyura=.08, caretaker=.73,
                 shelter=.51, market=.36, cart=.33)
    for prefix, rows in {
        "village":[.32,.36,.4,.08,.69,.95,.51,.4,.18,.36],
        "column":[.36,.08,.69,.18,.4,.18,.69,.36,.08,.18],
        "lane_guard":[.32,.35],
    }.items():
        table.update({f"{prefix}_{i}": age for i,age in enumerate(rows)})
    table.update(brother_1=.07,brother_3=.18)
    guards = (SRC / "patrol_roster.gd").read_text(encoding="utf-8")
    years = {name:int(a) for name,a in re.findall(
        r'&"(\w+)":\s*\[\s*Vector4\([^)]+\),\s*Vector4\([^)]+\),\s*Vector4\((\d+),', guards)}
    assert len(years) == 13
    years.update(depot_clerk=57, depot_driver=45, depot_operator=22,
                 dispatch_runner=29, dispatch_officer=49, gate_driver=38,
                 mess_cook=47, loaders_0=39, loaders_1=22, queue_1=23, queue_2=38,
                 supply_0=34, supply_1=24, relief_0=48, relief_1=25, mill_porter=34)
    table.update({"patrol_"+n: (a-9)/68 for n,a in years.items()})
    for book,counts in {"way":{4:1,5:1,7:2,8:2,9:2}, "road":{2:1,4:1,5:2,6:1},
                        "approach":{2:1,4:1,5:1,6:2,7:2}}.items():
        for leg,count in counts.items():
            for i in range(count):
                table[f"lane_guard_{book}_{leg}_{i}"] = .32
    return table


# sRGB offsets, sun spots, flush, identifying mark (x, y, radius).
# Landmarks persist across time jumps. They are fictional design decisions.
PALETTE = {
    "cast_girl": ((5,2,-1), .92,.52, (34,-10,.8)),
    "dunya": ((-3,-8,-12), .13,.71, (-52,1,1.14)),
    "nyura": ((8,10,12), .79,.34, (27,-15,.79)),
    "hamlet_child": ((-6,-7,-4), .31,.41, (39,-26,.86)),
    "cast_vera": ((1,-2,1), .32,.63, (-42,-22,.71)),
    "cast_teacher": ((4,4,8), .19,.37, (-22,55,.91)),
    "cast_anna": ((-5,-8,-10), .55,.49, (60,-11,1.21)),
    "cast_neighbour": ((-7,-11,-10), .36,.77, (-53,-28,1.38)),
    "cast_polya": ((-7,-7,-5), .55,.60, (48,-30,.94)),
    "cast_liza": ((-4,-3,3), .13,.39, (23,65,.93)),
    "kolya": ((2,-1,-4), .45,.46, (34,-21,1.04)),
    "lida": ((4,1,3), .28,.57, (-56,3,1.04)),
    "lida_brother": ((-1,-3,-5), .49,.43, (-60,-18,.94)),
}


def ramp(x):
    v = np.clip(x,0.,1.)
    return v*v*(3.-2.*v)


def bake(job):
    name,age = job
    stem = name.removesuffix("_later")
    seed = crc32(("bryansk/"+stem).encode())
    rng = np.random.default_rng(seed)
    u = rng.uniform
    n = 640 if stem in PALETTE or stem.startswith("cast_") else 448
    pixel = 192/n
    axis = (np.arange(n,dtype=F)+.5)*pixel-96
    x,y = np.meshgrid(axis,-axis)
    a = np.abs(x)

    def field(scale):
        size = max(4, round(192/scale))
        raw = rng.standard_normal((size,size),dtype=F)
        return zoom(raw,n/size,order=1,grid_mode=True,mode="reflect")*1.46

    def bell(v):
        return np.exp(-v*v)

    def spot(dx,dy,rx,ry):
        return bell((a-dx)/rx)*bell((y-dy)/ry)

    tone,sun,blush,mark = PALETTE.get(stem, (
        u(-10,9)+u(-5,5,3),u(.13,.74),u(.32,.68),
        (rng.choice([-1,1])*u(29,60),u(-35,8),u(.58,1.14))))
    # Vascular colour and melanin vary at different spatial scales.
    low,meso,red,patch = field(24),field(6.7),field(2.6),field(1.13)
    grain = rng.standard_normal((n,n),dtype=F)
    cheek = spot(48,-6,25,22)
    nose = spot(0,-6,16,19)
    forehead = spot(0,63,46,22)
    orbit = spot(40,25,20,12)
    trough = spot(41,14,18,6)
    lips = spot(0,-42,25,7)
    ridge = spot(40,44,23,5)
    age_lines = ramp((age-.17)/.73)
    dry = ramp((age-.07)/.65)
    composite = np.full((n,n,3),[190.,148.,125.],F)
    composite += np.asarray(tone,F)

    def pigment(density,tint):
        composite[:] += density[:,:,None]*np.asarray(tint,F)

    pigment(.64*low+.48*meso+.32*patch+.22*grain, (4.4,4.7,4.3))
    pigment(.28*red+.41*meso+.2*patch,(1,-3.3,-2.5))
    pigment(blush*(cheek+.5*nose)*(.95+.22*red+.39*low), (8,-10,-6))
    pigment((orbit*.49+trough)*(.65+.45*age+.19*meso),(-16,-16,-7))
    pigment(ridge*.49+age_lines*forehead*.56,(-12,-14,-13))
    pigment(lips, (5,-11,-4))
    # Sun spots in several sizes. A single physical spot controls pigment,
    # surface height and roughness. No baked light direction or AO shadow.
    def dots(density,radius):
        points = np.zeros_like(x)
        count = int(192**2*density)
        p = rng.integers(0,n,(2,count))
        points[p[0],p[1]] = u(.33,1.,count)
        sigma = radius/pixel
        return np.minimum(1.,gaussian_filter(points,sigma)*F(6.28*sigma*sigma))

    sun_zone = .67*cheek+.68*spot(24,2,31,11)+.34*forehead+.12
    flecks = (dots(.145,.36)+dots(.034,.65)*1.13)*sun*sun_zone
    flecks *= np.clip(1.+.33*meso, .35,1.44)
    pigment(flecks,(-35,-43,-35))
    age_spots = age_lines*dots(.014,1.12)*(.7+.43*cheek+.16*red)
    pigment(age_spots,(-25,-30,-24))
    mx,my,size = mark
    mole = bell((x-mx)/size)*bell((y-my)/size)
    pigment(mole,(-74,-79,-60))
    pores = dots(.68,.255)*(.37+.39*dry+.46*nose+.17*cheek)
    pigment(pores, (-7,-9,-9))

    # Break up the long creases with short branching folds around the eyes.
    # Their sign and locations remain constant on the bind pose.
    line = np.zeros_like(x)
    for i in range(3):
        curve = y-53-i*7.7-.0019*x*x+.48*meso+.08*patch+u(-2.,2.)
        line += bell(curve/(.4+.22*age))*bell((x-u(-8.,8.))/u(28.,49.))
    for slope in [-.84,-.43,-.14,.28]:
        curve = y-24.-(a-55.)*(slope+u(-.11,.11))+.41*meso+.07*red
        line += bell(curve/.45)*spot(65,23,8,17)
    line += .88*bell((y-14.-.024*(a-40)**2+.29*red)/.59)*spot(40,14,14,6)
    line += .97*bell((a-17.+.48*(y+16.)+.63*meso)/.92)*spot(27,-33,17,17)
    line *= (age_lines+.05)*np.clip(.77+.24*red,.31,1.2)
    pigment(line, (-19,-19,-17))
    # Angle of the grooves turns towards the temples. Slope is negative
    # height derivative in +X and +Y (row order goes downwards).
    fibres = np.sin(.085*x*y+.31*red+2.7*patch)
    height = .013*patch+.019*red+.048*meso+.018*grain*(.47+.41*dry)
    height += .009*fibres-.067*pores-.134*line+.091*mole-.012*age_spots
    down,right = np.gradient(height,pixel)
    rough = .617+.044*dry+.027*meso+.033*patch+.018*grain+.033*pores
    rough += .031*cheek-.109*nose-.041*forehead+.051*line-.024*orbit
    packed = np.stack([128.-right*234.,128.+down*234.,255.*np.clip(rough,.39,.84)],axis=-1)
    raw = np.concatenate((composite,packed),axis=1)
    path = OUT/(name+".png")
    Image.fromarray(np.uint8(np.clip(np.rint(raw),0,255))).save(path,compress_level=4)
    header = path.with_suffix(".png.import")
    if not header.exists():
        header.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n'
                          '[params]\n\ncompress/mode=0\ncompress/normal_map=2\n'
                          'mipmaps/generate=true\ndetect_3d/compress_to=0\n',encoding="utf-8")
    return name


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names",nargs="*")
    parser.add_argument("--jobs",type=int,default=3)
    args = parser.parse_args()
    OUT.mkdir(exist_ok=True,parents=True)
    table = profiles()
    with ProcessPoolExecutor(args.jobs) as pool:
        result = list(pool.map(bake, [(key,table[key]) for key in args.names or table]))
    print(len(result), "face charts in", OUT)
