"""Build original game props. Python 3.10+, standard library. All design dimensions in mm."""
import argparse
from collections import defaultdict
import json
from math import cos, sin, pi, tau, sqrt, exp, copysign
from pathlib import Path
import random
import struct
import zlib

ROOT = Path(__file__).resolve().parent
PROPS = json.loads((ROOT / "props.json").read_text(encoding="utf-8"))


def cross(a, b, c):
    x, y, z = [v - u for u, v in zip(a, b)]
    i, j, k = [v - u for u, v in zip(a, c)]
    return y*k-z*j, z*i-x*k, x*j-y*i


def signed(x, p):
    return 0 if abs(x)<1e-10 else copysign(abs(x)**p, x)


def palette():
    # 256-sample grayscale lookup, embedded so the GLB remains self-contained.
    def chunk(key, data):
        return struct.pack(">I",len(data))+key+data+struct.pack(">I",zlib.crc32(key+data))
    header = struct.pack(">2I5B",256,8,8,2,0,0,0)
    line = bytes([0])+bytes(v for v in range(256) for _ in range(3))
    return (bytes.fromhex("89504E470D0A1A0A")+chunk(b"IHDR",header)
            +chunk(b"IDAT",zlib.compress(line*8))+chunk(b"IEND",b""))


class Model:
    def __init__(self, item):
        self.item = item
        self.rng = random.Random("village01/" + item["id"])
        self.faces = defaultdict(list)

    def face(self, material, points, part="Base"):
        for i in range(1, len(points)-1):
            self.faces[part, material].append((points[0], points[i], points[i+1]))

    def join(self, material, low, high, part="Base"):
        for i in range(len(low)):
            self.face(material, (low[i-1], high[i-1], high[i], low[i]), part)

    def solid(self, material, centre, size, bevel=0, power=.18, n=24, part="Base", axis="y"):
        x,y,z = centre
        w,h,d = size
        if axis == "z":
            h,d = d,h
        w,d = w/2,d/2
        e = min(bevel, w*.8,d*.8,h*.4)
        section = [(-h/2, e), (h/2,e)]
        if e:
            section[1:1] = [(-h/2+e,0), (h/2-e,0)]
        prev = None
        for a,b in section:
            ring = []
            for i in range(n):
                t = tau*i/n
                u,v = (w-b)*signed(cos(t),power), (d-b)*signed(sin(t),power)
                ring.append((x+u,y+a,z+v) if axis == "y" else (x+u,y-v,z+a))
            if prev is None:
                self.face(material, ring, part)
            else:
                self.join(material, prev, ring, part)
            prev = ring
        self.face(material, ring[::-1], part)

    def revolved(self, material, center, section, n=40):
        x,y,z = center
        rings = [[(x+r*cos(tau*i/n),y+a,z+r*sin(tau*i/n)) for i in range(n)] for r,a in section]
        for i in range(len(rings)):
            self.join(material, rings[i-1], rings[i])

    def paper(self, w, h, d, folds, level):
        # A continuous thin sheet. Folds are shallow compression ridges.
        nx,nz = 20,26
        top, bottom = {},{}
        for i in range(nx+1):
            for j in range(nz+1):
                u,v = i/nx-.5,j/nz-.5
                curl = max(0,u-v-.82)**2*23
                dip = sum(exp(-((v+.028*u-c)*46)**2) for c in folds)
                y = .4*sin(8*u-1)*cos(6*v+1)+curl-.56*dip+self.rng.uniform(-.05,.05)
                x = u*w*(.971 if abs(v)==.5 and abs(u)==.5 else 1)
                z = v*d+self.rng.uniform(-.19,.19)
                top[i,j] = (x,y+h*.28,z)
                bottom[i,j] = (x,y-h*.28,z)
        for i in range(nx):
            for j in range(nz):
                corners = [(i,j),(i,j+1),(i+1,j+1),(i+1,j)]
                self.face(level,[top[p] for p in corners])
                self.face(level-3,[bottom[p] for p in reversed(corners)])
                for a,b in zip(corners,corners[1:]+corners[:1]):
                    if a[0]==b[0] and a[0] in (0,nx) or a[1]==b[1] and a[1] in (0,nz):
                        self.face(level-12,(top[b],top[a],bottom[a],bottom[b]))

    def bread(self):
        n = 72
        prev = None
        for j in range(35):
            t = -1.02+j*(pi/2+1.02)/35
            ring,levels = [],[]
            for i in range(n):
                a = tau*i/n
                x = 90*signed(cos(a),.8)*cos(t)
                z = 60*signed(sin(a),.8)*cos(t)
                y = 44*sin(t)
                cut = min(abs(x-.38*z-c) for c in [-40,0,40])
                depth = exp(-(cut/3.6)**2)*max(0,sin(t))**.45*max(0,1-(z/46)**4)
                y += .85*sin(5*a+2*t)*cos(t)+self.rng.uniform(-.72,.72)-depth*6.5
                ring.append((x,y,z))
                levels.append((65 if depth>.3 else 37 if t>.22 else 26)+self.rng.choice([-4,0,0,0,4]))
            if prev is None:
                self.face(24,ring)
            else:
                for i in range(n):
                    self.face(levels[i],(prev[i-1],ring[i-1],ring[i],prev[i]))
            prev = ring
        self.face(37,ring[::-1])

    def bandage(self):
        self.revolved(73,(0,0,0),[(29,-40),(30,-38),(30,38),(29,40),(8,40),(7,38),(7,-38),(8,-40)])
        for k in range(8):
            r = 9+2.6*k
            for y in [-39.95,39.95]:
                self.revolved(56,(0,y,0),[(r,-.15),(r+.25,0),(r,.15),(r-.25,0)])
        for k in range(7):
            self.revolved(68,(0,k*11-33,0),[(30,-.45),(30.16,0),(30,.45),(29.9,0)])
        self.solid(77,(5,-1,29.52),(11,75,1.3),.4)

    def bundle(self):
        for i in range(9):
            self.solid(54+(i%3)*7,(self.rng.uniform(-1.5,1.5),i*3.86-15.44,self.rng.uniform(-1,1)),(236,3.8,166),.35,.09,32)
        for y in (-18.2,18.2):
            self.solid(26,(-23,y,0),(3,2.4,170),.55)
            self.solid(27,(0,y*1.03,8),(240,2.6,3),.55)
        for s in [-1,1]:
            self.solid(26,(-23,0,84*s),(3,37,2),.6)
            self.solid(27,(119*s,0,8),(2,37,3),.6)
        self.solid(22,(-23,19,8),(8,4,7),1,.8)

    def latch(self):
        self.solid(-23,(0,0,-21),(220,50,8),1.2,.22,32,axis="z")
        for x in (-57,57):
            self.solid(-35,(x,0,-4),(18,36,26),2,axis="z")
        for x in (-98,98):
            for y in (-14,14):
                self.solid(-48,(x,y,-16),(7,7,4),1,1,12,axis="z")
        self.solid(-42,(-11,0,-10),(179,14,13),1,part="Slider",axis="z")
        self.solid(-32,(-10,0,6),(10,10,23),1,1,16,"Slider","z")
        self.solid(-47,(-10,0,19),(24,24,12),2.6,1,24,"Slider","z")

    def hatch(self):
        for i in range(6):
            x = i*150-375
            self.solid([35,38,33,40,36,31][i],(x,-7,0),(147,36,900),2,.046)
            for k in range(7):
                self.solid(self.rng.choice([26,29,42]),(x+self.rng.uniform(-62,62),11.1,self.rng.uniform(-244,244)),(self.rng.uniform(1,3),.4,self.rng.uniform(60,350)),0,.55,8)
        for z in (-290,290):
            self.solid(-22,(0,13,z),(872,5,45),1,.12)
            for i in range(6):
                self.solid(-44,(i*150-375,16,z),(15,5,15),1,1,12)
        self.solid(-22,(0,13,135),(115,5,46),1)
        self.revolved(-37,(0,20,170),[(40+5*cos(tau*i/10),5*sin(tau*i/10)) for i in range(10)])
        self.solid(-44,(0,19,131),(26,12,16),2)

    def build(self):
        w,h,d = self.item["mm"]
        tag = self.item["id"]
        if tag in ("bread","bandage"):
            getattr(self,tag)()
        elif tag=="pass_bundle":
            self.bundle()
        elif tag=="door_latch":
            self.latch()
        elif tag=="cellar_hatch":
            self.hatch()
        else:
            folds,level = {"doc_kommandantur_order":([-.16,.16],75),
                           "doc_arbeitsamt_summons":([-.04],63),
                           "doc_registration_notice":([0],69),
                           "forged_pass":([],38)}[tag]
            self.paper(w,h,d,folds,level)
        return self.encode()

    def encode(self):
        # Recenter the complete assembly and normalize to the existing proxy.
        dims = list(zip(*(p for faces in self.faces.values() for tri in faces for p in tri)))
        center = [(min(a)+max(a))/2 for a in dims]
        scale = [s*.001/(max(a)-min(a)) for a,s in zip(dims,self.item["mm"])]
        def xyz(p):
            return tuple((v-c)*k for v,c,k in zip(p,center,scale))

        buf = bytearray()
        doc = dict(asset=dict(version="2.0",generator="Village props 1.0"),scene=0,
                   scenes=[dict(nodes=[0])],nodes=[dict(name="Prop",children=[])],
                   accessors=[],bufferViews=[],meshes=[],materials=[])
        def accessor(rows,kind="VEC3"):
            rows = list(rows)
            axes = list(zip(*rows))
            flat = [v for row in rows for v in row]
            data = struct.pack("<%df"%len(flat),*flat)
            idx = len(doc["accessors"])
            doc["bufferViews"].append(dict(buffer=0,byteOffset=len(buf),byteLength=len(data)))
            doc["accessors"].append(dict(bufferView=idx,componentType=5126,count=len(rows),
                                         type=kind,min=list(map(min,axes)),max=list(map(max,axes))))
            buf.extend(data)
            return idx

        # One shared palette texture per model. The first UV addresses its tone.
        groups = defaultdict(list)
        for (part,level),faces in self.faces.items():
            shade = (abs(level)*.01,.5)
            for tri in faces:
                pts = [xyz(p) for p in tri]
                n = cross(*pts)
                norm = sqrt(sum(v*v for v in n))
                if norm < 1e-14:
                    continue
                normal = tuple(v/norm for v in n)
                groups[part,level<0].extend((p,normal,shade) for p in pts)
        nodes = {}
        for (part,iron),verts in groups.items():
            if part not in nodes:
                nodes[part] = len(doc["nodes"])
                doc["nodes"][0]["children"].append(nodes[part])
                doc["nodes"].append(dict(name=part,mesh=len(doc["meshes"])))
                doc["meshes"].append(dict(primitives=[]))
            p,n,c = zip(*verts)
            mat = dict(baseColorFactor=[1,1,1,1],metallicFactor=.65 if iron else 0,
                       roughnessFactor=.56 if iron else .88,baseColorTexture=dict(index=0))
            doc["materials"].append(dict(name="Iron" if iron else "Matte",pbrMetallicRoughness=mat))
            prim = dict(attributes=dict(POSITION=accessor(p),NORMAL=accessor(n),TEXCOORD_0=accessor(c,"VEC2")),
                        material=len(doc["materials"])-1)
            doc["meshes"][doc["nodes"][nodes[part]]["mesh"]]["primitives"].append(prim)
        if "Slider" in nodes:
            keys = accessor([(0,),(.11,),(.21,),(.36,)],"SCALAR")
            poses = accessor([(x,0,0) for x in (0,.021,.021,0)])
            doc["animations"]=[dict(name="use",samplers=[dict(input=keys,output=poses,interpolation="LINEAR")],
                                    channels=[dict(sampler=0,target=dict(node=nodes["Slider"],path="translation"))])]
        png = palette()
        doc["images"]=[dict(name=self.item["id"]+"_tones",mimeType="image/png",bufferView=len(doc["bufferViews"]))]
        doc["bufferViews"].append(dict(buffer=0,byteOffset=len(buf),byteLength=len(png)))
        doc["samplers"]=[dict(magFilter=9729,minFilter=9729,wrapS=33071,wrapT=33071)]
        doc["textures"]=[dict(sampler=0,source=0)]
        buf.extend(png)
        buf.extend(bytes(-len(buf)%4))
        doc["buffers"] = [dict(byteLength=len(buf))]
        js = json.dumps(doc,separators=(",",":"),allow_nan=False).encode()
        js += b" "*(-len(js)%4)
        return (struct.pack("<4sII",b"glTF",2,28+len(js)+len(buf))+
                struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(buf),b"BIN\0")+buf)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--out",type=Path,required=True,help="New staging directory outside Godot")
    cli.add_argument("--only",choices=[p["id"] for p in PROPS])
    args = cli.parse_args()
    base = args.out.resolve()
    if any((p/"project.godot").exists() for p in (base,*base.parents)):
        cli.error("Use a staging directory outside the game")
    dest = base/"assets/models"
    dest.mkdir(parents=True,exist_ok=True)
    for entry in PROPS:
        if args.only and args.only!=entry["id"]:
            continue
        data = Model(entry).build()
        with (dest/(entry["id"]+".glb")).open("xb") as file:
            file.write(data)
        print(entry["id"],len(data))
