shader_type spatial;
render_mode sss_mode_skin;
#include "res://src/rendering/shaders/scatter89.gdshaderinc"
#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"
#include "res://src/rendering/shaders/palm106.gdshaderinc"
#include "res://src/rendering/shaders/nail107.gdshaderinc"
// Rest coordinates (mm) survive skinning. Joint colour, nail beds and
// creases should stay in place as the fingers curl around a prop.
uniform vec3 complexion : source_color = vec3(.741,.546,.435);
uniform float age : hint_range(0.,1.) = .14;
uniform float soil : hint_range(0.,1.) = .33;
uniform float damp : hint_range(0.,1.) = .0;
#include "res://src/player/pads88.gdshaderinc"
#include "res://src/player/contact107.gdshaderinc"
#include "res://src/player/pair109.gdshaderinc"
#include "res://src/player/flex109.gdshaderinc"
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
varying vec2 palmChart108;
varying float join108;
varying vec3 relief109;
const float mcp[5] = float[5](34.,37.,35.,28.,32.);
const float dip[5] = float[5](56.,61.,57.,45.,56.);
const float last[5] = float[5](17.,18.,17.,15.,20.);
const float width[5] = float[5](8.4,8.6,8.,7.,10.1);

void vertex(){
	// Godot supplies the skinned position in the skeleton's local space.
	vec3 p=VERTEX*1000.;
	int own=int(round(UV2.y))-1;
	palmChart108=UV;
	join108=.0;
	relief109=vec3(.0);
	float socket108=.0;
	vec3 thumbNormal109=NORMAL;
	if(own>=0){
		vec4 root=roots108[own];
		palmChart108=vec2(root.x+UV.x,UV.y-root.z);
		join108=smoothstep(1.,own==4?24.:14.,UV.y);
		if(own==4 && UV.y<24.){
			// Turn the first part of the thumb into the thenar mound.
			// Its root wraps around the radial aperture. The distal end
			// follows the original bones, including hand-authored overrides.
			float anchor=1.-smoothstep(1.,24.,UV.y);
			vec3 axis=normalize(pads88[12].xyz-root.xyz);
			vec3 mound;
			p=socket109(p,UV,UV2.x,axis,oppose106,mound,thumbNormal109);
			palmChart108=mix(palmChart108,vec2(mound.x,-mound.z),anchor);
			VERTEX=p*.001;
		}
	}
	if(own<0){
		socket108=smoothstep(8.,18.,UV.y)*(1.-smoothstep(42.,53.,UV.y))*
				smoothstep(13.,23.,-UV.x)*(1.-smoothstep(.2,.82,UV2.x));
	}
	if(own==4)socket108=1.-smoothstep(9.,24.,UV.y);
	if(socket108>.0){
		// Blend on both sides of the same topological edge. Computing
		// normals from the pre-pose thumb would expose its old steep
		// inner wall as a bright band at grazing incidence.
		vec3 moundNormal=normalize(vec3(.48*p.x,p.y-.5,.29*(p.z+30.)));
		if(own==4)moundNormal=normalize(mix(moundNormal,thumbNormal109,.77*smoothstep(1.,16.,UV.y)));
		NORMAL=normalize(mix(NORMAL,moundNormal,socket108));
	}
	free106=1.;
	seed106=hand_seed91+.47*sign(determinant(mat3(MODEL_MATRIX)));
	if(own<0){
		if(contact88.w>.0){
			vec4 prop106=wrist_hit107(p,own,frame88,contact88.xyz,bread107);
			free106=mix(1.,smoothstep(.15,4.,prop106.w),contact88.w);
		}
		vec2 chart106=vec2(-UV.x,(UV.y+24.)*(104./103.));
		vec3 shift106=NORMAL*palm_mm106(chart106,UV2.x,drive106(),seed106,age,free106);
		relief109.z=pad109(UV,UV2.x,oppose106,free106);
		shift106+=NORMAL*relief109.z;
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
	if(own!=4){
		vec2 heads;
		vec3 raised=heads109(palmChart108,UV2.x,heads);
		p+=raised;
		VERTEX+=raised*.001;
		relief109.xy=heads;
		relief109.z+=dot(raised,NORMAL);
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
		// Collateral pads at either side of the folded hinge. The
		// central extensor stays broader than the two shoulders.
		float flank107=smoothstep(.03,.31,UV2.x)*(1.-smoothstep(.45,.94,UV2.x));
		vec3 correction92=bend92.xyz*bulge92+NORMAL*(.16*bend92.w*flank107*fall92*fall92);
		float roll109=fall92*fall92*min(1.,bend92.w/1.53)*smoothstep(.0,.68,UV2.x);
		float flank109=hill106(vec2(abs(UV.x)-3.58,delta92+.74),vec2(2.84,5.6));
		float hood109=roll109*(.29+.51*flank109);
		correction92+=NORMAL*hood109;
		relief109+=vec3(.37*roll109,.52*roll109*flank109,hood109);
		p+=correction92;
		VERTEX+=correction92*.001;
	}
	float freedom108=own<0?1.:smoothstep(1.,own==4?21.:9.,UV.y);
	vec2 shade108;
	vec4 other=contact108(p,NORMAL,own,freedom108,shade108);
	float soft=1.-.94*smoothstep(.04,.66,UV2.x);
	float pulp107=.47;
	if(own>=0 && own<5){
		float distal107=(UV.y-dip[own])/last[own];
		float crown107=smoothstep(.04,.44,distal107)*(1.-smoothstep(.83,1.,distal107));
		pulp107=(.44+.56*crown107)*smoothstep(.08,.84,-UV2.x);
	}
	vec3 shift=split108(p,own,other,freedom108);
	vec3 pressure107=vec3(shade108.x,.38*shade108.y,.0);
	vec3 original107=NORMAL;
	if(own>=0 && seam107.z>=.0){
		vec4 cuffHit107=wool107(p+shift,cloth107,seam107,.0);
		if(cuffHit107.w<7.6)shift+=cushion107(cuffHit107,original107,1.,soft,pulp107,pressure107,NORMAL);
	}
	if(own>=0 && layers107.x>.0){
		vec4 wrapHit107=wool107(p+shift,wrap107,vec3(.0),layers107.y);
		if(wrapHit107.w<7.6)shift+=cushion107(wrapHit107,original107,layers107.x,soft,pulp107,pressure107,NORMAL);
	}
	if(pressure109>.0){
		vec3 next=p+shift;
		shift+=yield109(next,own,visitor109(next),original107,soft,pulp107,pressure107,NORMAL);
	}
	if(body109.w!=.0)shift+=body_stop109(p+shift,original107,soft,pulp107,pressure107,NORMAL);
	if(own>=0 && other.w<3.1 && dot(shift,shift)>.0025){
		// A second pass covers three fingers meeting at the same place
		// and a change of nearest link after clearing a cuff.
		vec3 next=p+shift;
		shift+=split108(next,own,neighbours88(next,own),freedom108);
		NORMAL=normalize(mix(NORMAL,-other.xyz,.24*shade108.y));
	}
	if(contact88.w>.0){
		// Last constraint uses the already deformed point. A neighbouring
		// pad or a raised cuff must not push the finger back into a prop.
		vec4 obj=wrist_hit107(p+shift,own,frame88,contact88.xyz,bread107);
		if(obj.w<7.6)shift+=cushion107(obj,original107,contact88.w,soft,pulp107,pressure107,NORMAL);
	}
	VERTEX+=shift*.001;
	response88=pressure107;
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
	// Web and ring indices are shared. Do not interpolate a synthetic
	// digit ID or draw a false nail across a transition triangle.
	vec2 p=join108>.0?UV:palmChart108;
	int index=join108>.0?int(round(UV2.y)):0;
	// Noise coordinates are continuous across the last palm row and
	// the first finger row, including their hardware derivatives.
	vec2 st=palmChart108+vec2(.0,UV2.x*2.);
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
	vec4 plateShape107=vec4(.0);
	float rim=.0;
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
		float arch108=back*smoothstep(42.,66.,palmChart108.y)*(.75+.33*cos(.39*palmChart108.x));
		blush=mix(arch108,.6*line(nearest,8.,pixel)+.46*smoothstep(.2,.8,v)+.31*line(p.y,6.,pixel),join108);
		fold=.59*line(offset,.58,pixel)+.29*line(offset+1.45,.49,pixel)+.27*line(offset-1.6,.6,pixel);
		fold*=.44*back+.87*pad;
		// Fit the distal chart to this rig's sculpted root, free edge and tip.
		float tip91=.394*clamp(v/.152,0.,1.)+.706*clamp((v-.152)/.75,0.,1.)
			+.26*clamp((v-.902)/.098,0.,1.);
		float phase91=min(p.y/mcp[i],1.)+clamp((p.y-mcp[i])/(dip[i]-mcp[i]),0.,1.);
		surface91.x=u*(1.+.17*smoothstep(.0,.32,v));
		joint91=vec2(phase91+tip91,float(index));
		plateShape107=plate107(surface91,joint91,seed106,true);
		nail=cover107(plateShape107,UV2.x);
		rim=back*line(plateShape107.x+.18,.26,pixel);
		height+=.038*nail-.029*rim;
	}
	float rough=(cells(st*.74)-.5)*(1.-smoothstep(.47,1.3,pixel));
	float dry=.44*pore+.27*rough;
	vec3 tint=complexion*skin*(.984+.083*broad+.086*dry);
	tint*=vec3(1.+.059*blush,1.-.104*blush,1.-.054*blush);
	tint*=vec3(1.)+vec3(.061,.144,.123)*relief109.x+vec3(.018,-.073,-.082)*relief109.y;
	height+=.75*relief109.z;
	tint=mix(tint,tint*vec3(1.127,1.088,1.15),pad);
	tint*=1.-(.079+.042*age)*fold;
	tint*=1.-soil*(.073+.25*max(.0,rough)+.24*rim);
	vec3 plate=complexion*vec3(1.07,1.08,1.26)+vec3(.024,.01,.014);
	tint=mix(tint,plate,nail);
	tint*=1.-rim*(.094+.207*soil);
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
	ALBEDO=tint*(vec3(1.)-vec3(.58,.68,.73)*response88.x);
	AO=1.-response88.x;
	AO_LIGHT_AFFECT=.31;
	ROUGHNESS=mix(.649+.039*rough-.18*damp,.385,nail);
	vec3 common108=ALBEDO;
	vec3 baseNormal108=NORMAL;
	hand_maps91(surface91,joint91,age,nail,VERTEX,NORMAL,ALBEDO,ROUGHNESS);
	if(index==0){
		palm_surface106(vec2(surface91.x*36.,joint91.x*104.),UV2.x,drive106(),seed106,age,free106,
			VERTEX,NORMAL,ALBEDO,ROUGHNESS);
	}
	if(index>0){
		float curl107=index==5?oppose106:tension105[clamp(index-1,0,3)];
		vec2 force107=vec2(max(response88.y,contact88.w*curl107*.74),curl107);
		digit_surface107(surface91,joint91,plateShape107,nail,force107,age,seed106,soil,
				VERTEX,NORMAL,ALBEDO,ROUGHNESS);
	}
	if(index>0 && join108<1.){
		vec2 chart=vec2(-palmChart108.x/36.,UV2.x);
		vec2 phase=vec2((palmChart108.y+24.)/103.,-1.);
		float matte=.649+.039*rough-.18*damp;
		hand_maps91(chart,phase,age,.0,VERTEX,baseNormal108,common108,matte);
		palm_surface106(vec2(chart.x*36.,phase.x*104.),UV2.x,drive106(),seed106,age,free106,
				VERTEX,baseNormal108,common108,matte);
		ALBEDO=mix(common108,ALBEDO,join108);
		ROUGHNESS=mix(matte,ROUGHNESS,join108);
		NORMAL=normalize(mix(baseNormal108,NORMAL,join108));
	}
	SPECULAR=.302+.124*nail+.041*damp;
	vec3 transport89=hand_transport89(distal89,nail,max(response88.y,response88.x),footprint89(VERTEX));
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(1.,.217,.093,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
}
