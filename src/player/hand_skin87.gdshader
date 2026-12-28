shader_type spatial;
render_mode sss_mode_skin;
#include "res://src/rendering/shaders/scatter89.gdshaderinc"
#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"
#include "res://src/rendering/shaders/palm106.gdshaderinc"
// Rest coordinates (mm) survive skinning. Joint colour, nail beds and
// creases should stay in place as the fingers curl around a prop.
uniform vec3 complexion : source_color = vec3(.741,.546,.435);
uniform float age : hint_range(0.,1.) = .14;
uniform float soil : hint_range(0.,1.) = .33;
uniform float damp : hint_range(0.,1.) = .0;
#include "res://src/player/pads88.gdshaderinc"
uniform mat4 frame88;
uniform vec4 contact88;
uniform vec4 hinges92[10];
uniform vec4 tension105;
uniform float oppose106;
varying float free106;
varying float seed106;
vec3 drive106(){
	return vec3(oppose106,dot(tension105,vec4(.19,.21,.29,.31)),contact88.w);
}
varying vec3 response88;
const float mcp[5] = float[5](34.,37.,35.,28.,32.);
const float dip[5] = float[5](56.,61.,57.,45.,56.);
const float last[5] = float[5](17.,18.,17.,15.,20.);
const float width[5] = float[5](8.4,8.6,8.,7.,10.1);

vec4 obstacle88(vec3 p){
	vec3 q=(frame88*vec4(p,1.)).xyz;
	vec4 hit=vec4(0.,1.,0.,q.y);
	if(contact88.y<.0){
		hit.y=q.y<0. ? -1. : 1.;
		hit.w=abs(q.y)+contact88.y;
	}
	if(contact88.y>.0){
		vec3 ir=1./max(contact88.xyz,vec3(.001));
		if(contact88.x<=.0) ir.x=0.;
		vec3 scaled=q*ir;
		vec3 gradient=scaled*ir;
		float mag=max(.00001,length(gradient));
		float rho=length(scaled);
		hit=vec4(gradient/mag,(rho-1.)*rho/mag);
	}
	hit.xyz=transpose(mat3(frame88))*hit.xyz;
	return hit;
}

void vertex(){
	// Godot supplies the skinned position in the skeleton's local space.
	vec3 p=VERTEX*1000.;
	int own=int(round(UV2.y))-1;
	free106=1.;
	seed106=hand_seed91+.47*sign(determinant(mat3(MODEL_MATRIX)));
	if(own<0){
		if(contact88.w>.0)free106=mix(1.,smoothstep(.15,4.,obstacle88(p).w),contact88.w);
		vec2 chart106=vec2(-UV.x,(UV.y+24.)*(104./103.));
		vec3 shift106=NORMAL*palm_mm106(chart106,UV2.x,drive106(),seed106,age,free106);
		p+=shift106;
		VERTEX+=shift106*.001;
		// Locate the four tendons in the undeformed palm chart. Keep
		// the arch out of the heel and away from the contact pads.
		float along=smoothstep(1.,36.,UV.y)*(1.-smoothstep(54.,72.,UV.y));
		float dorsal=along*smoothstep(.15,.83,UV2.x);
		float spacing=11.2+4.8*smoothstep(4.,66.,UV.y);
		vec4 d=(vec4(UV.x)+spacing*vec4(1.5,.5,-.5,-1.5))/3.25;
		vec4 ridges=exp(-d*d)*tension105;
		float bulge=dot(ridges,vec4(.86))*dorsal;
		p.y+=bulge;
		VERTEX.y+=bulge*.001;
		NORMAL=normalize(NORMAL+vec3(.39*dorsal*dot(d,ridges),.0,.0));
	}
	// Restore the dorsal ridge on bent joints in posed space. The
	// centre of each knuckle follows the measured bone bisector, even
	// if a prop drove the skeleton directly. Fade before the nail root.
	if(own>=0 && own<5 && UV2.x>.0){
		int h92=UV.y<.5*(mcp[own]+dip[own])?0:1;
		float delta92=UV.y-(h92==0?mcp[own]:dip[own]);
		float band92=delta92/(h92==0?6.7:4.5);
		float fall92=max(.0,1.-band92*band92);
		vec4 bend92=hinges92[2*own+h92];
		float bulge92=fall92*fall92*UV2.x*bend92.w;
		vec3 correction92=bend92.xyz*bulge92;
		p+=correction92;
		VERTEX+=correction92*.001;
	}
	vec4 other=neighbours88(p,own);
	float soft=1.-.94*smoothstep(.04,.66,UV2.x);
	float pad=own<0 ? .77 : .63+.37*smoothstep(.36,.79,-UV2.x);
	float facing=smoothstep(-.07,.72,-dot(NORMAL,other.xyz));
	float between=(1.-smoothstep(-.4,7.,other.w))*facing;
	float squeeze=.5*clamp(-other.w,0.,1.44)*soft*facing;
	vec3 shift=other.xyz*squeeze;
	float shade=.46*between;
	float pressure=.44*between;
	float edge=0.;
	if(contact88.w>.0){
		vec4 obj=obstacle88(p);
		float facingObj=smoothstep(-.12,.73,-dot(NORMAL,obj.xyz));
		float load=contact88.w*facingObj;
		// Flatten only the loaded side, displace tissue at the edges of
		// the print and preserve the hard nail. Bound every correction.
		float contact=load*(1.-smoothstep(.03,3.8,obj.w));
		float falloff=load*(1.-smoothstep(.0,9.,obj.w));
		float bulge=load*smoothstep(.0,2.1,obj.w)*(1.-smoothstep(2.1,5.7,obj.w));
		float depth=clamp(-obj.w,0.,1.96);
		shift*=1.-contact;
		shift+=soft*pad*(obj.xyz*load*depth+NORMAL*bulge*.46);
		pressure=max(pressure,contact*soft);
		edge=bulge*soft;
		shade=max(shade,.37*contact+.24*falloff);
		NORMAL=normalize(mix(NORMAL,-obj.xyz,contact*soft*.43));
	}
	VERTEX+=shift*.001;
	response88=vec3(shade,pressure,edge);
}

float grain(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.11369,.13787,.10987));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
float cells(vec2 uv) {
	vec2 i=floor(uv);
	vec2 f=fract(uv);
	f=f*f*(3.-2.*f);
	return mix(mix(grain(i),grain(i+vec2(1.,0.)),f.x),
			mix(grain(i+vec2(0.,1.)),grain(i+vec2(1.)),f.x),f.y);
}
float line(float d,float w,float pixel) {
	return 1.-smoothstep(.0,w+pixel,abs(d));
}
void fragment() {
	vec2 p=UV;
	int index=int(round(UV2.y));
	vec2 st=p+vec2(float(index)*70.,UV2.x*2.);
	float pixel=max(.016,length(fwidth(st))*.56);
	float broad=cells(st*.137)-.5;
	float fine=1.-smoothstep(.18,.73,pixel);
	float pore=(cells(st*3.1)-.5)*fine;
	float back=smoothstep(.04,.41,UV2.x);
	float pad=smoothstep(.04,.46,-UV2.x);
	float skin=clamp(.81+.35*COLOR.r,.78,1.08);
	float fold=.0;
	float blush=.0;
	float distal89=.0;
	float nail=.0;
	float root=.0;
	float rim=.0;
	float edge=.0;
	float height=.0;
	vec2 surface91=vec2(-p.x/36.,UV2.x);
	vec2 joint91=vec2((p.y+24.)/103.,-1.);
	if(index==0) {
		float x=p.x;
		float y=p.y;
		blush=back*smoothstep(42.,66.,y)*(.75+.33*cos(.39*x));
	} else {
		int i=clamp(index-1,0,4);
		float u=p.x/width[i];
		float v=(p.y-dip[i])/last[i];
		distal89=smoothstep(.06,.71,v);
		float nearest=p.y-(p.y<.5*(mcp[i]+dip[i])?mcp[i]:dip[i]);
		float offset=nearest+.68*u*u+.34*broad;
		blush=.6*line(nearest,8.,pixel)+.46*smoothstep(.2,.8,v)+.31*line(p.y,6.,pixel);
		fold=.59*line(offset,.58,pixel)+.29*line(offset+1.45,.49,pixel)+.27*line(offset-1.6,.6,pixel);
		fold*=.44*back+.87*pad;
		// Fit the distal chart to this rig's sculpted root, free edge and tip.
		float tip91=.394*clamp(v/.152,0.,1.)+.706*clamp((v-.152)/.75,0.,1.)
			+.26*clamp((v-.902)/.098,0.,1.);
		float phase91=min(p.y/mcp[i],1.)+clamp((p.y-mcp[i])/(dip[i]-mcp[i]),0.,1.);
		surface91.x=u*(1.+.17*smoothstep(.0,.32,v));
		joint91=vec2(phase91+tip91,float(index));
		// Crown and cuticle follow the sculpted nail. The pale lunula is
		// distinct from the lighter free edge, even on a thumbnail.
		float a=(v-.527+.015*u)/.375;
		float b=u/(.595+.037*v);
		float dist=(1.-pow(abs(a),4.)-pow(abs(b),3.))*.96;
		float aa=max(.074,.86*pixel);
		nail=back*smoothstep(-aa,aa,dist);
		rim=back*line(dist+.18,.31,pixel);
		root=nail*(1.-smoothstep(.238,.303,v+.20*u*u));
		edge=nail*smoothstep(.811,.851,v+.115*u*u+.014*broad);
		height+=.12*nail-.069*rim;
	}
	float rough=(cells(st*.74)-.5)*(1.-smoothstep(.47,1.3,pixel));
	float dry=.44*pore+.27*rough;
	vec3 tint=complexion*skin*(.984+.083*broad+.086*dry);
	tint*=vec3(1.+.059*blush,1.-.104*blush,1.-.054*blush);
	tint=mix(tint,tint*vec3(1.127,1.088,1.15),pad);
	tint*=1.-(.14+.08*age)*fold;
	tint*=1.-soil*(.073+.25*max(.0,rough)+.24*rim);
	vec3 plate=complexion*vec3(1.07,1.08,1.26)+vec3(.024,.01,.014);
	plate+=vec3(.069,.061,.055)*root;
	plate=mix(plate,vec3(.582,.432,.313)*(.99-.35*soil),edge);
	tint=mix(tint,plate,nail);
	tint*=1.-rim*(.159+.291*soil);
	height+=.023*dry*(1.-nail)-.048*fold;
	// Finite surface gradient in view space, independent of UV seams
	// and of the mirrored skeleton used by the left hand.
	vec3 dx=dFdx(VERTEX)*1000.;
	vec3 dy=dFdy(VERTEX)*1000.;
	vec3 r1=cross(dy,NORMAL);
	vec3 r2=cross(NORMAL,dx);
	float det=dot(dx,r1);
	vec3 grad=(dFdx(height)*r1+dFdy(height)*r2)*sign(det)/max(1.e-6,abs(det));
	NORMAL=normalize(NORMAL-clamp(grad,vec3(-.25),vec3(.25)));
	// Pressure blanches the loaded surface. A warmer rim surrounds it.
	tint*=vec3(1.)+vec3(.07,.17,.13)*response88.y+vec3(.055,-.059,-.042)*response88.z;
	ALBEDO=tint*(1.-.75*response88.x);
	AO=1.-response88.x;
	AO_LIGHT_AFFECT=.21;
	ROUGHNESS=mix(.649+.039*rough-.18*damp,.385,nail);
	hand_maps91(surface91,joint91,age,nail,VERTEX,NORMAL,ALBEDO,ROUGHNESS);
	if(index==0){
		palm_surface106(vec2(surface91.x*36.,joint91.x*104.),UV2.x,drive106(),seed106,age,free106,
			VERTEX,NORMAL,ALBEDO,ROUGHNESS);
	}
	SPECULAR=.302+.124*nail+.041*damp;
	vec3 transport89=hand_transport89(distal89,nail,max(response88.y,response88.x),footprint89(VERTEX));
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(1.,.217,.093,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
}
