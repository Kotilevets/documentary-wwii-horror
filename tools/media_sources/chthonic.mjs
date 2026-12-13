// Offline model source. Run with Node.js from the project root:
// node tools/media_sources/chthonic.mjs
// Only the armature and inverse bind matrices are shared with the animation rig.
// Surface 0 is the creature, surface 1 is the woven shoulder wrap.
// Coordinates are metres, facing +Z. All details are in the same skin.
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const models = fileURLToPath(new URL('../../assets/models/', import.meta.url));
const rig = readFileSync(models + 'fal_review/human/rig.glb');
const end = 20 + rig.readUInt32LE(12);
const source = JSON.parse(rig.subarray(20, end));
const skin = source.skins[0];
const acc = source.accessors[skin.inverseBindMatrices];
const view = source.bufferViews[acc.bufferView];
const start = end + 8 + (view.byteOffset || 0) + (acc.byteOffset || 0);
const ibm = rig.subarray(start, start + acc.count * 64);
if (skin.joints.length !== 24 || acc.type !== 'MAT4') throw Error('Expected the 24-joint rig');
const names = skin.joints.map(i => source.nodes[i].name);

const {sin, cos, PI, abs, sqrt, max, min} = Math;
const tau = PI * 2;
const add = (a,b) => a.map((v,i) => v+b[i]);
const sub = (a,b) => a.map((v,i) => v-b[i]);
const mul = (a,n) => a.map(v => v*n);
const dot = (a,b) => a.reduce((s,v,i) => s+v*b[i],0);
const cross = ([a,b,c],[d,e,f]) => [b*f-c*e,c*d-a*f,a*e-b*d];
const norm = v => mul(v,1/(Math.hypot(...v)||1));
const mix = (a,b,t) => add(mul(a,1-t),mul(b,t));
const clamp = t => max(0,min(1,t));
const X = [1,0,0], Y = [0,1,0], Z = [0,0,1];
let seed = 16416;
const rnd = () => (seed = Math.imul(seed,1664525)+1013904223 >>> 0) / 4294967296;

// Named joints are preferable to hardcoded indices if the GLB is repacked.
function joint(name) {
    const i = names.indexOf(name);
    if (i < 0) throw Error('No joint ' + name);
    return i;
}
function origin(id) {
    // Bind matrices of this rig contain uniform centimetre scale and rotation.
    const m = Array.from({length:16},(_,i) => ibm.readFloatLE(id*64+i*4));
    const col = i => m.slice(i,i+3);
    return [0,4,8].map(i => -dot(col(i),col(12))/dot(col(i),col(i)));
}
const head=joint('Head'), hips=joint('Hips'), spine=joint('Spine'), neck=joint('neck');
const root = id => [id,0,0];
const blend = (a,b,t) => [a,b,clamp(t)];
function torso([,y]) {
    const chain = [hips,joint('Spine02'),joint('Spine01'),spine];
    const k = max(0,min(2,Math.floor((y-1.0266)/.122)));
    return blend(chain[k],chain[k+1],(y-1.0266)/.122-k);
}
function surface() {
    return {pos:[], normal:[], color:[], uv:[], weights:[], joints:[], indices:[]};
}
const creature=surface(), cloth=surface();
let mesh=creature;
// UV.x carries a material tag. UV.y is the local coordinate along a strand.
const HIDE=0, IVORY=1, BLACK=2, EYE=3, RIB=4, MANTLE=5, IRON=6, WRAP=7;
function vertex(p, bind, shade, tag, v) {
    const [a,b,t] = typeof bind === 'function' ? bind(p) : typeof bind === 'number' ? root(bind) : bind;
    const c = clamp(shade);
    mesh.pos.push(...p);
    mesh.normal.push([0,0,0]);
    mesh.color.push(c,c,c,1);
    mesh.uv.push(tag,v);
    mesh.joints.push(a,b,0,0);
    mesh.weights.push(1-t,t,0,0);
    return mesh.normal.length-1;
}
function triangle(a,b,c) {
    const pos = n => mesh.pos.slice(n*3,n*3+3);
    const n = norm(cross(sub(pos(b),pos(a)),sub(pos(c),pos(a))));
    for (const i of [a,b,c]) mesh.normal[i]=add(mesh.normal[i],n);
    mesh.indices.push(a,b,c);
}
function grid(rows, n, emit, open=false) {
    const offset=mesh.normal.length;
    for(let i=0;i<rows;i++) for(let j=0;j<n;j++)
        emit(i,j,j*tau/n,i/(rows-1));
    for(let i=1;i<rows;i++) for(let j=0;j<n-(open?1:0);j++) {
        const a=offset+(i-1)*n+j, b=a-j+(j+1)%n;
        triangle(a,b,a+n);
        triangle(a+n,b,b+n);
    }
}
// Horizontal profiles [height, half-width, depth, forward, sideways, value].
function loft(rings, bind, shade, tag=HIDE, n=20, sculpt=null) {
    grid(rings.length,n,(i,j,t,v)=>{
        const [y,rx,rz,z=0,x=0,k=1]=rings[i];
        const p=[x+rx*sin(t),y,z+rz*cos(t)];
        const s=sculpt ? sculpt(p,t,v,i,j) : 1;
        vertex(p,bind,shade*k*s,tag,v);
    });
}
function oval(p,r,bind,shade,tag=HIDE,n=12,lat=8,tilt=0) {
    grid(lat+1,n,(i,j,t,v)=>{
        const a=(v-.5)*3.135;
        const x=sin(t)*cos(a)*r[0], y=sin(a)*r[1];
        vertex(add(p,[x*cos(tilt)-y*sin(tilt),x*sin(tilt)+y*cos(tilt),r[2]*cos(t)*cos(a)]),
            bind,shade,tag,v);
    });
}
// Parallel transport keeps a tube's ribs and cloth seams aligned through bends.
function strand(points,radii,bind,shade,tag=HIDE,n=8,flat=1,rough=0,axis=null) {
    let u=axis;
    grid(points.length,n,(i,j,t,v)=>{
        const d=norm(sub(points[min(i+1,points.length-1)], points[max(0,i-1)]));
        if(j===0) {
            if(!u) u=abs(dot(d,X))>.88 ? Z:X;
            u=norm(sub(u,mul(d,dot(u,d))));
        }
        const w=cross(d,u);
        const r=radii[i]*(1+rough*(.6*cos(5*t)+.25*sin(3*t+i)+.15*rnd()));
        const p=add(points[i],add(mul(u,r*cos(t)),mul(w,r*flat*sin(t))));
        vertex(p,bind,shade*(1+rough*sin(t*5)),tag,v);
    });
}
const spike=(p,r,bind,c,tag=HIDE,n=7) =>
    strand(p,p.map((_,i)=>r*((1-i/(p.length-1))**.78+.012)),bind,c,tag,n,.87,.09);
const sides=[-1,1];
const mirror=(s,points) => points.map(([x,y,z])=>[x*s,y,z]);

// Hollow waist, high hunched back and the fluted black hide beneath the ribs.
loft([[.82,.051,.056,-.045],[.88,.148,.106,-.04],[.99,.155,.106,-.04],
      [1.06,.124,.088,-.03],[1.135,.098,.081,-.034],[1.20,.12,.099,-.033],
      [1.29,.168,.125,-.036],[1.37,.205,.135,-.035],[1.426,.213,.13,-.05],
      [1.47,.169,.118,-.058],[1.515,.121,.092,-.069],[1.555,.08,.063,-.052],
      [1.58,.04,.05,-.015]],torso,.058,HIDE,36,
      (p,t,v)=>{p[2]+=.009*cos(t*10+v*1.1);return .84+.22*sin(t*10+v*1.1)});
oval([0,1.53,-.01],[.092,.133,.094],neck,.031,BLACK);
for(const s of sides) {
    // The ribs curl out from the sternum and point back into the spine.
    for(let k=0;k<6;k++) {
        const y=1.42-.047*k, w=[.194,.197,.18,.16,.135,.117][k], z=.102-.007*k;
        const pts=[[.012,y-.055,z-.006],[w*.32,y-.032,z+.007],[w*.65,y,z-.007],
                   [w*.89,y+.005,z-.046],[w,y-.002,-.033],[w*.86,y-.023,-.113],
                   [w*.49,y-.06,-.164],[.008,y-.073,-.16]];
        strand(mirror(s,pts),[.006,.016,.02,.018,.016,.014,.011,.002],torso,
            .224-.021*k,RIB,9,.65,.1);
    }
    for(let k=0;k<4;k++) {
        const u=.027*k;
        spike(mirror(s,[[.025+u,1.322,.082-u*.4],[.034+u,1.15,.048-u*.27],
            [.082+u*.36,1.05,.034],[.093+u*.72,.937,.028]]),.013,torso,.073,HIDE);
    }
}
strand([[0,1.065,.054],[0,1.195,.078],[0,1.29,.116],[0,1.399,.121],[0,1.47,.072]],
    [.002,.012,.014,.024,.004],torso,.23,IVORY,9,.53,.2);
for(let i=0;i<10;i++) {
    const y=1.029+.053*i, z=-.128-.048*sin(i*.27);
    spike([[0,y,z+.045],[0,y+.024,z-.027],[0,y+.065,z-.067-i*.004]],.027,torso,.134,IRON);
}


// Skull: a long broken nasal bridge above a lightless mouth. Eye pits are
// inset behind a layered brow and the rim of each cheekbone.
oval([0,1.655,.023],[.111,.137,.125],head,.014,BLACK,22,12);
loft([[1.545,.025,.025,.122],[1.572,.06,.052,.11],
      [1.617,.078,.073,.079],[1.66,.102,.095,.044],
      [1.703,.115,.104,.033],[1.743,.105,.093,.017],
      [1.78,.075,.079,.005],[1.799,.032,.04,.006],[1.806,.002,.003,.008]],
     head,.43,IVORY,28,(p,t,v)=>{p[2]+=.004*sin(t*9);return .88+.1*cos(t*12)+.07*sin(v*18+t*5)});
oval([0,1.525,.134],[.065,.082,.054],head,.006,BLACK,16,8);
loft([[1.54,.013,.012,.208],[1.562,.035,.032,.185],
    [1.596,.034,.037,.177],[1.662,.017,.031,.144],
    [1.717,.024,.026,.13],[1.755,.008,.015,.1]],
    head,.61,IVORY,11,(p,t,v)=>{p[2]+=.012*max(0,cos(t))**8;return .92+.08*cos(4*t)});
for (const s of sides) {
    const m=pts=>mirror(s,pts);
    oval([s*.056,1.656,.135],[.048,.036,.027],head,.005,BLACK,18,8,.35*s);
    // Small recessed, cold gleams. Only the shoulder writes the red stencil.
    oval([s*.054,1.656,.161],[.013,.0055,.0045],head,1,EYE,12,6,.35*s);
    strand(m([[.004,1.669,.163],[.032,1.683,.165],[.068,1.703,.158],
              [.095,1.714,.123],[.12,1.746,.046],[.125,1.754,-.024]]),
           [.006,.02,.023,.025,.023,.002],head,.553,IVORY,9,.79,.095);
    strand(m([[.019,1.617,.17],[.055,1.619,.158],[.092,1.642,.122],
              [.11,1.679,.079],[.115,1.721,.024]]),
           [.005,.012,.019,.016,.006],head,.42,IVORY,8,.84,.065);
    spike(m([[.105,1.658,.094],[.123,1.619,.108],[.095,1.568,.146],[.07,1.51,.173]]),.021,head,.34,IVORY);
    // Split jaw with bony hooked prongs and irregular teeth.
    strand(m([[.099,1.633,.04],[.099,1.559,.085],[.064,1.48,.126],
        [.042,1.461,.171],[.017,1.467,.201]]),[.012,.018,.016,.012,.003],head,.31,IVORY,8,.75,.1);
    oval([s*.017,1.567,.215],[.009,.017,.006],head,.006,BLACK,10,5,.23*s);
    for(let i=0;i<5;i++){
        const x=.007+i*.011, z=.193-i*.004;
        const y=1.555+i*.003;
        spike(m([[x,y,z-.007],[x+.003,y-.015,z],[x-.003,y-.029-rnd()*.021,z+.009]]),
            .0065,head,.55,IVORY,6);
        spike(m([[x,1.463,z-.018],[x,1.479,z],[x+.003,1.496+rnd()*.011,z+.003]]),
            .005,head,.4,IVORY,5);
    }
    // Antlers grow backwards before turning up. Branch lengths differ on
    // either side; bevelled rings around the base pick up the moonlight.
    const tip = s>0 ? .032 : -.012;
    const main=m([[.074,1.72,.016],[.118,1.785,.004],[.177,1.803,-.026],
        [.242,1.821,-.066],[.298,1.878,-.101],[.32,1.935,-.112],
        [.313,1.99+tip,-.099],[.287,2.053+tip,-.066],[.27,2.095+tip,-.003]]);
    strand(main,[.043,.039,.033,.026,.022,.017,.013,.008,.0006],head,.23,RIB,13,.85,.155);
    const forks=[
       [[.132,1.789,-.004],[.135,1.847,.017],[.166,1.909,.036],[.191,1.947+tip,.076]],
       [[.18,1.81,-.028],[.209,1.874,-.04],[.205,1.948+tip,-.037],[.18,2.035+tip,-.011]],
       [[.244,1.825,-.056],[.294,1.846,.005],[.327,1.888,.075],[.344,1.929,.091]],
       [[.288,1.87,-.093],[.36,1.908,-.102],[.4,1.972,-.086],[.417,2.019-tip,-.049]],
       [[.318,1.94,-.108],[.343,1.995,-.158],[.358,2.046,-.186],[.35,2.094-tip,-.205]]
    ];
    forks.forEach((f,i)=>spike(m(f),.021-i*.0021,head,.26+i*.031,RIB,9));
    if(s<0) spike(m([[.368,1.925,-.1],[.411,1.934,-.173],[.442,1.969,-.202]]),.009,head,.29,RIB);
    for(let i=0;i<5;i++){
        const p=mix(main[0],main[1],.22+i*.18),d=norm(sub(main[1],main[0]));
        strand([add(p,mul(d,-.006)),p,add(p,mul(d,.006))],[.035,.045-i*.001,.034],
            head,.31-i*.02,IVORY,12,.98,.08);
    }
    // Fine rootlets descend from the sockets as a ragged veil.
    for(let i=0;i<8;i++){
        const x=.091+.017*rnd(),z=.06-i*.016;
        spike(m([[x,1.69,z],[x+.024,1.602,z-.014],[x+.055,1.538,z+.025],
            [x+.037,1.467-rnd()*.095,z+.097]]),.006+rnd()*.009,head,.033+rnd()*.047,MANTLE,6);
    }
}
// Shoulder mantle. Layered, split pinions leave the arm free beneath it.
for (const s of sides) {
    for(let i=0;i<24;i++){
        const a=i/23*2.7-.85, t=rnd(), y=1.427+.034*rnd();
        const x=.12+cos(a)*(.075+.038*rnd()), z=-.051-sin(a)*.113;
        const d=.055+.123*t, lift=.048+.12*rnd();
        const pts=mirror(s,[[x*.64,y-.055,z*.76],[x,y,z],
            [x+d*.4*cos(a),y+lift*.62,z-d*.47*sin(a)],
            [x+d*cos(a),y+lift,z-d*sin(a)-.057]]);
        strand(pts,[.027,.03,.017,.0004],torso,.045+.106*rnd(),MANTLE,7,.46,.12);
    }
}


// Split coat, legs and talons. Coat panels are partly weighted to the thighs.
for(let i=0;i<32;i++) {
    const t=i*tau/32, dr=.08*(rnd()-.5), l=.22+.19*rnd()+.21*max(0,-cos(t));
    const x=sin(t), z=cos(t), thigh=joint((x>0?'Left':'Right')+'UpLeg');
    const bind=([,y])=>blend(hips,thigh,.82*clamp((.935-y)*3.2));
    const pts=[[x*.124,1.028,-.033+.097*z],[x*.16,.935,-.036+.113*z],
        [x*.195,.808,-.042+.154*z],[x*.217+dr,.89-l*.75,-.088+.162*z],
        [x*.232+dr*1.35,.845-l,-.16+z*.194]];
    strand(pts,[.019,.034,.033,.025,.001],bind,.034+.061*rnd(),MANTLE,6,.35,.08,[z,0,-x]);
}
for(let i=0;i<3;i++) {
    const y=1+i*.025;
    loft([[y-.02,.15,.108,-.034],[y-.015,.157,.114,-.034],[y+.008,.154,.115,-.034],
          [y+.014,.147,.106,-.034]],hips,i==1?.047:.131,IRON,24,
          (p,t)=>{p[1]+=.024*sin(t+i*1.88);return 1});
}
for(const s of sides) {
    const id=name=>joint((s>0?'Left':'Right')+name);
    const thigh=id('UpLeg'), calf=id('Leg'), foot=id('Foot');
    const hp=origin(thigh), knee=origin(calf), heel=origin(foot);
    const shin=([,y])=>blend(calf,thigh,(y-knee[1]+.06)/.13);
    const leg=[add(hp,[0,.091,0]),hp,mix(hp,knee,.32),mix(hp,knee,.77),knee,
        add(mix(knee,heel,.25),[0,0,-.021]),add(mix(knee,heel,.49),[0,0,-.028]),
        mix(knee,heel,.87),heel,add(heel,[0,-.063,0])];
    strand(leg,[.044,.086,.084,.059,.058,.068,.054,.03,.044,.028],shin,.046,HIDE,17,1.18,.083);
    oval(add(knee,[0,0,.043]),[.053,.066,.029],calf,.135,IRON);
    for(let i=-1;i<=1;i++) spike([add(knee,[i*.026,0,.051]),add(mix(knee,heel,.34),[i*.023,0,.056]),
         add(heel,[i*.017,-.021,.038])],.011,calf,.142,RIB);
    const boot=add(heel,[0,.077-heel[1],.035]);
    oval(boot,[.052,.063,.099],foot,.041,HIDE,16,8);
    // Tendons from the ankle split into three staggered toes.
    for(let i=-1;i<=1;i++) {
        strand([[i*.021,.074,-.021],[i*.032,.045,.049],[i*.032,.02,.08],[i*.037,-.016,.116]]
            .map(p=>add(boot,p)),[.009,.013,.012,.008],foot,.127,RIB,7);
        const path=[[.028*i,.02,.04],[.032*i,-.019,.098],[.041*i,-.021,.151-.019*abs(i)],
            [.045*i,-.069,.187-.018*abs(i)]].map(d=>add(boot,d));
        strand(path,[.018,.024,.015,.001],foot,.208,IVORY,8);
    }

    const arm=id('Arm'),elbow=id('ForeArm'),hand=id('Hand');
    const a=origin(arm),b=origin(elbow),c=origin(hand);
    const point=(t,off)=>add(mix(a,b,t),[off*s,0,0]);
    const d=norm(sub(c,b)), outside=norm(cross(d,Z));
    const wrist=add(c,mul(d,-.014));
    const sleeve=p=>blend(arm,elbow,(b[1]+.055-p[1])/.111);
    strand([point(-.24,-.05),a,point(.22,.011),point(.74,.018),b,mix(b,c,.25),mix(b,c,.82),c],
        [.047,.088,.089,.073,.054,.065,.037,.036],sleeve,.046,HIDE,17,1,.082);
    oval(point(.027,.008),[.095,.087,.10],arm,.059,MANTLE,16,9);
    for(let i=-1;i<=1;i++) {
        const side=[i*.026,0,.047];
        spike([add(b,side),add(mix(b,c,.25),mul(side,1.2)),add(c,mul(side,.69))],.012,elbow,.177,RIB);
    }
    spike([b,add(b,[s*.058,.048,-.13]),add(b,[s*.086,.116,-.206])],.044,elbow,.087,IRON);
    // Wrist and articulated silhouette of the long fingers.
    oval(c,[.038,.04,.038],hand,.068,HIDE,10,7);
    strand([wrist,add(wrist,mul(d,.054)),add(wrist,mul(d,.105)),add(wrist,mul(d,.137))],
        [.033,.056,.049,.015],hand,.068,HIDE,11,.68,0,Z);
    for(let i=0;i<5;i++){
        const w=i-1.6;
        const rad=i===4?.013:.011;
        const base=add(wrist,mul(d,i===4?.041:.091));
        const reach=i===4?.109:.221-.024*abs(w);
        const pointAt=(l,z,u)=>add(add(add(base,mul(d,l*reach)),mul(Z,z)),mul(outside,u*s));
        const digit=[pointAt(-.15,w*.019,0),pointAt(.27,w*.029,.004),pointAt(.63,w*.033,-.006),
            pointAt(.83,w*.03,-.022),pointAt(1,w*.023,-.053)];
        strand(digit,[rad,rad*1.23,rad*.81,rad*.56,.00055],hand,.224,IVORY,7,.94,.085);
        oval(digit[1],[rad*1.32,rad*1.4,rad*1.32],hand,.105,IRON,7,5);
    }
    if(s<0){
        for(let i=0;i<8;i++){
            const t=i*tau/8;
            spike([point(.25,0),add(point(.094,.057),[.031*cos(t),.042,.061*sin(t)]),
                add(point(-.08,.128),[.069*cos(t),.079*rnd(),.121*sin(t)])],.035,arm,.083,MANTLE);
        }
        continue;
    }
    // A broad dyed gauze wrap on the anatomical left deltoid. Each layer
    // has its own bias and raised hems. Knot and torn ends share the arm.
    mesh=cloth;
    const axis=norm(sub(b,a)), U=norm(cross(Z,axis)), V=cross(axis,U);
    const ring=(t,l,r)=>add(add(point(l,.011),mul(U,r*cos(t))),mul(V,r*sin(t)));
    for(let layer=0;layer<5;layer++){
        grid(7,40,(i,j,t,v)=>{
            const r=.0945+.0027*layer+.002*sin(6*t+layer)+[0,.003,.001,.002,.001,.0035,0][i];
            const l=.072+.109*layer+.19*v+.055*sin(t+layer*2.35)+.009*cos(t*5+layer);
            const c=[.52,1,.73,.85,.77,1,.51][i]*(.91+.075*cos(7*t+layer));
            vertex(ring(t,l,r),arm,c,WRAP,v);
        });
    }
    const knot=ring(.47,.47,.108);
    oval(knot,[.027,.023,.037],arm,.84,WRAP,10,6,.45);
    for(let i=0;i<2;i++){
        const paths=[[0,0,0],[.033,-.03,.026-i*.032],[.052,-.079,.071-i*.087],
            [.097,-.128,.059-i*.083],[.109+i*.028,-.157-i*.068,.027-i*.097]];
        strand(paths.map(p=>add(knot,p)),[.009,.024,.018,.014,.002],arm,.78-i*.14,WRAP,8,.21,0,Z);
    }
    mesh=creature;
}


// Native GLB, no external buffers, textures, scripts or embedded clips.
const gltf={
    asset:{version:'2.0',generator:'Chthonic / project mesh builder'},
    scene:0,scenes:source.scenes,nodes:source.nodes,skins:[skin],
    materials:['Ash','Red linen'].map((name,i)=>({name,doubleSided:true,
        pbrMetallicRoughness:{baseColorFactor:i?[.81,.008,.01,1]:[1,1,1,1],metallicFactor:0,roughnessFactor:.83}})),
    meshes:[{name:'Chthonic',primitives:[]}],accessors:[],bufferViews:[],buffers:[]
};
gltf.nodes.find(n=>n.mesh===0).name='Creature';
let bytes=0;
const chunks=[];
function store(data,type,code,count,bounds={}) {
    const index=gltf.bufferViews.length;
    gltf.bufferViews.push({buffer:0,byteOffset:bytes,byteLength:data.length});
    gltf.accessors.push({bufferView:index,componentType:code,count,type,...bounds});
    const pad=(4-data.length%4)%4;
    chunks.push(data,Buffer.alloc(pad));
    bytes+=data.length+pad;
    return index;
}
skin.inverseBindMatrices=store(ibm,'MAT4',5126,acc.count);
for(const [material,m] of [creature,cloth].entries()){
    const n=m.normal.length;
    if(n>=65536 || !m.pos.every(Number.isFinite)) throw Error('Invalid mesh');
    const arr=(values,type,int=false,bounds={})=>{
        const blob=int?new Uint16Array(values):new Float32Array(values);
        return store(Buffer.from(blob.buffer),type,int?5123:5126,type==='SCALAR'?values.length:n,bounds);
    };
    const limits=[0,1,2].map(k=>m.pos.filter((_,i)=>i%3===k));
    const attributes={
        POSITION:arr(m.pos,'VEC3',false,{min:limits.map(a=>min(...a)),max:limits.map(a=>max(...a))}),
        NORMAL:arr(m.normal.flatMap(norm),'VEC3'),COLOR_0:arr(m.color,'VEC4'),
        TEXCOORD_0:arr(m.uv,'VEC2'),JOINTS_0:arr(m.joints,'VEC4',true),WEIGHTS_0:arr(m.weights,'VEC4')
    };
    gltf.meshes[0].primitives.push({attributes,indices:arr(m.indices,'SCALAR',true),material});
    console.log(gltf.materials[material].name, n, 'vertices',m.indices.length/3,'triangles');
}
gltf.buffers.push({byteLength:bytes});
let json=JSON.stringify(gltf);
while(json.length%4) json+=' ';
const words=(...values)=>Buffer.from(new Uint32Array(values).buffer);
writeFileSync(models+'chthonic.glb',Buffer.concat([
    words(0x46546c67,2,28+json.length+bytes,json.length,0x4e4f534a),
    Buffer.from(json),words(bytes,0x004e4942),...chunks
]));

