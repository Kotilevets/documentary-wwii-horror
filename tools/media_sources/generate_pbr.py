"""Offline procedural grayscale material drafts. Python 3.10+, numpy, Pillow.
No downloads. The script creates three new PNGs per material in a staging folder.
"""
import argparse
import json
from pathlib import Path
import zlib

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
SURFACES = [row["id"] for row in json.loads((ROOT/"queue.json").read_text(encoding="utf-8"))["surfaces"]]
TAU = np.pi*2


def smooth(v):
    x = np.clip(v,0,1)
    return x*x*(3-2*x)


def tile(key,n):
    rng = np.random.default_rng(zlib.crc32(("pbr-v1/"+key).encode()))
    y,x = np.indices((n,n),dtype=np.float32)/n

    def noise(cols,rows=None):
        rows = rows or cols
        a = rng.uniform(-1,1,(rows,cols)).astype(np.float32)
        px,py = x*cols,y*rows
        i,j = px.astype(int),py.astype(int)
        u,v = smooth(px-i),smooth(py-j)
        return ((1-v)*((1-u)*a[j,i]+u*a[j,(i+1)%cols])+
                v*((1-u)*a[(j+1)%rows,i]+u*a[(j+1)%rows,(i+1)%cols]))

    def bevel(t,width):
        return smooth(np.abs((t+.5)%1-.5)/width)

    def cells(cols,rows,u,v):
        # Periodic distance to the two closest jittered points.
        sites = rng.uniform(.14,.86,(rows,cols,2))
        u,v = u*cols,v*rows
        i,j = np.floor(u).astype(int),np.floor(v).astype(int)
        one,two = np.full_like(u,9.),np.full_like(u,9.)
        for k in (-1,0,1):
            for l in (-1,0,1):
                off = sites[(j+k)%rows,(i+l)%cols]
                d = (u-i-l-off[:,:,0])**2+(v-j-k-off[:,:,1])**2
                two = np.minimum(two,np.maximum(one,d))
                one = np.minimum(one,d)
        return np.sqrt(one), np.sqrt(two)-np.sqrt(one)

    broad = noise(4)*.52+noise(9)*.3+noise(22)*.18
    fine = noise(58)*.44+noise(112)*.3+noise(186)*.26
    micro = rng.uniform(-1,1,(n,n)).astype(np.float32)
    grit = .68*fine+.23*micro
    metal = 0
    strength = 3.2
    rough = .83+.11*broad-.10*grit
    if key in ("wood","plank","planks","door_planks","log","logs","charred","board"):
        vertical = key in ("door_planks","board","log","charred")
        u,v = (x,y) if vertical else (y,x)
        grain = noise(88,5) if vertical else noise(5,88)
        hair = noise(190,12) if vertical else noise(12,190)
        offset = noise(4,3)
        waves = np.sin(TAU*(u*39+.76*offset+.11*grain))
        detail = .14*grain+.06*waves+.08*hair+.05*grit
        count = {"logs":5,"planks":7,"door_planks":6,"board":4,"plank":5}.get(key,0)
        t = u*count+.014*fine+.022*broad
        body = bevel(t,.054) if count else 1
        if key=="logs":
            body = body*(.42+.58*np.sqrt(np.maximum(0,1-((t%1)*2-1)**2)))
        h = .46*body+detail
        color = (.49 if key!="board" else .62)+.085*broad+.63*detail-.24*(1-body)
        if key=="charred":
            near,gap = cells(24,11,x+.018*broad,y)
            h = h*.54+.24*smooth(gap/.11)
            color = .16+.06*broad+.085*grit+.08*smooth(gap/.11)
            rough = .94+.04*fine
    elif key in ("plaster","paint","stove","brick"):
        h = .12*broad+.19*fine+.035*micro
        color = {"paint":.54,"stove":.74,"plaster":.67,"brick":.46}[key]+h*.4+.05*broad
        if key=="brick":
            v = y*10+.04*fine+.035*broad
            u = x*5+.5*(np.floor(v)%2)+.028*fine
            face = bevel(v,.094)*bevel(u,.055)
            h = .55*face+h*.46
            color += .18*(1-face)+.04*noise(6)
        elif key=="paint":
            flake = smooth((broad+.24*fine-.28)*22)
            h = .075*flake+h*.29
            color += .13*flake
            rough = .59+.22*flake+.06*fine
        elif key=="stove":
            h *= .55
    elif key in ("metal","truck"):
        oxide = smooth((broad+.36*fine+.08*micro-.13)*8)
        if key=="truck":
            metal = smooth((fine+.25*broad-.43)*16)*(1-oxide)
            h = .08*metal+.035*fine
            color = .30+.086*broad+.045*fine+.17*metal
            rough = .61+.10*broad-.19*metal
        else:
            metal = 1-oxide
            h = .075*oxide+.064*fine+.012*micro
            color = .49-.21*oxide+.065*fine+.05*broad
            rough = .47+.38*oxide+.06*fine
    elif key in ("sand","canvas","roof"):
        if key=="roof":
            reed = noise(108,4)+.48*noise(194,6)
            lap = bevel(3*y+.15*broad+.11*reed,.17)
            h = .18*reed+.19*lap+.046*grit
            color = .49+.41*h+.06*broad
        else:
            count = 32 if key=="sand" else 58
            a = TAU*(x*count+.055*noise(6))
            b = TAU*(y*count+.055*noise(5))
            weave = np.sin(a)*np.sin(b)+.35*(np.cos(2*a)+np.cos(2*b))
            h = .12*weave+.035*grit
            color = (.53 if key=="sand" else .40)+.085*broad+.62*h+.045*micro
            strength = 1.65
    elif key in ("hedge","bark","stone"):
        if key=="hedge":
            near,gap = cells(17,25,x+.025*broad,y+.032*noise(5))
            h = .31*smooth(gap/.14)-.38*near+.07*fine+.11*broad
            color = .235+.34*h+.15*broad+.05*fine
        elif key=="bark":
            near,gap = cells(18,6,x+.023*broad+.005*fine,y+.023*broad)
            h = .28*smooth(gap/.18)+.115*noise(72,10)+.11*fine
            color = .265+.45*h+.095*broad
        else:
            h = .31*broad+.105*noise(13)+.18*grit
            color = .47+.43*h+.055*micro
    else:
        assert key in ("ground","earth","road","ash")
        grit_scale = dict(ground=.21,earth=.17,road=.11,ash=.08)[key]
        pebbles = smooth((fine+.25*noise(24)-.33)*6)
        h = .28*broad+grit_scale*(grit+pebbles*.74)
        color = dict(ground=.42,earth=.39,road=.52,ash=.45)[key]+.48*h+.045*micro
        if key=="ash":
            rough = .96+.04*grit
    # Y in rows grows downward, while the green channel encodes tangent +Y up.
    dx = (np.roll(h,1,1)-np.roll(h,-1,1))*strength*n/1024
    dy = (np.roll(h,-1,0)-np.roll(h,1,0))*strength*n/1024
    normal = np.stack((dx,dy,np.ones_like(h)),axis=2)
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    radius = max(1,n//80)
    avg = sum(np.roll(h,step,axis) for step in (radius,-radius) for axis in (0,1))*.25
    ao = np.clip(1.-np.maximum(0,avg-h)*.75,.48,1.)
    return dict(albedo=np.stack((color,)*3,axis=2),normal=normal*.5+.5,
                orm=np.stack((ao,rough,np.broadcast_to(metal,h.shape)),axis=2))


if __name__=="__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--out",type=Path,required=True)
    cli.add_argument("--size",type=int,choices=(256,512,1024),default=512)
    cli.add_argument("--only",nargs="+",choices=SURFACES)
    args = cli.parse_args()
    base = args.out.resolve()
    if any((p/"project.godot").exists() for p in (base,*base.parents)):
        cli.error("Use a staging directory outside the game")
    for key in args.only or SURFACES:
        dest = base/"assets/textures/pbr"/key
        dest.mkdir(exist_ok=True,parents=True)
        for channel,data in tile(key,args.size).items():
            if not np.isfinite(data).all():
                raise ValueError(key)
            rgb = np.rint(np.clip(data,0,1)*255).astype("uint8")
            with (dest/(channel+".png")).open("xb") as f:
                Image.fromarray(rgb).save(f,"PNG")
        print(key,flush=True)
