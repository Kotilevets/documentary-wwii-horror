// Material in undeformed millimetres. Linear colour, real scale. The
// artist controls melanin and age per actor without replacing the atlas.
// Physical targets override this small inward offset. Shots with only
// an authored glance use a neutral conversational distance of 2.4 m.
uniform float vergence95 = .175;
uniform vec4 iris87 = vec4(.094,.074,.042,2.4);

float seed87(vec2 uv87) {
	vec3 z87 = fract(vec3(uv87.xyx)*vec3(.1031,.1030,.0973));
	z87 += dot(z87,z87.yzx+33.33);
	return fract((z87.x+z87.y)*z87.z);
}

float variation87(vec2 uv87){
	vec2 f87=fract(uv87);
	f87=f87*f87*(3.-2.*f87);
	vec2 c87=floor(uv87);
	return mix(mix(seed87(c87),seed87(c87+vec2(1.,0.)),f87.x),
		mix(seed87(c87+vec2(.0,1.)),seed87(c87+1.),f87.x),f87.y)-.5;
}

// 0 = actual lower rim, 1 = upper rim. The two edges of the cornea
// move with their lids even in portraits using a different head shape.
float aperture89(float code89) {
	return clamp((255.*code89-194.)/30.,0.,1.);
}

#include "res://src/rendering/shaders/cornea90.gdshaderinc"

void wet_response89(float code89, inout float rough89, inout float shine89) {
	float h89=aperture89(code89);
	// A subpixel sliver becomes a broad, weak highlight, not a bright
	// point. The same filter handles a blink and a distant onlooker.
	float visible89=1.-smoothstep(.085,.45,fwidth(h89));
	float crest89=1.-smoothstep(.0,.105,abs(h89-.047));
	float overhang89=smoothstep(.57,.98,h89);
	rough89=mix(.37,.191-.068*crest89+.086*overhang89,visible89);
	shine89=mix(.082,(.271+.081*crest89)*(1.-.73*overhang89),visible89);
}

// Refraction at a convex cornea displaces the iris relative to the
// reflected sky. The iris rotates with the gaze, the lid shadow does not.
vec3 living_eye(vec3 base, vec2 uv, vec2 aim, float lid, float side87, vec2 sight87, float code89) {
	float px87=clamp(.65*length(fwidth(uv)),.055,2.3);
	float near87=1.-smoothstep(.42,1.51,px87);
	vec2 look87=clamp(target88(aim,lid),vec2(-5.4,-3.45),vec2(5.4,3.45));
	// Both pupils turn towards the same target. Keep the limbus inside
	// the exposed globe even when the head has not yet caught up.
	float turn95=clamp(vergence95,0.,.8)*(1.-smoothstep(2.4,5.4,abs(look87.x)));
	look87.x=clamp(look87.x-side87*turn95,-5.4,5.4);
	vec2 d87=uv-look87-sight87*.81;
	d87.x*=.95+.19*abs(sight87.x);
	float r87=length(d87);
	float angle87=atan(d87.y,d87.x+.0001);
	float pupil87=clamp(iris87.w+.18+living88.z-.085*turn95+.21*action84.y-.1*action84.z,1.88,2.94);
	// The two irises share a colour family, with separate crypts and
	// radial striations. Unit vectors keep the pattern continuous at PI.
	float seed95=relief94.x*1.953+.173*side87;
	float radius87=6.18+.16*sin(relief94.x*2.);
	float irisMask87=1.-smoothstep(radius87-.21-px87,radius87+.22+px87,r87);
	float rim87=smoothstep(radius87-1.23,radius87-.19,r87);
	float band87=(r87-pupil87)/max(1.,radius87-pupil87);
	float collarette87=1.-smoothstep(.03,.22,abs(band87-.325-.061*sin(11.*angle87)));
	float ray87=sin(19.*angle87+.69*sin(7.*angle87+complexion87.y)+.41*r87);
	float weave87=sin(51.*angle87+ray87*1.1-.27*r87);
	float fleck87=.85+.19*ray87*near87+.16*weave87*(1.-smoothstep(.105,.32,px87));
	vec3 pigment87=mix(iris87.rgb,vec3(.079),.22)*.86*(fleck87+collarette87*.23+smoothstep(-2.,3.,-d87.y)*.36);
	if (near87>.002) {
		vec2 polar95=d87/max(r87,.25);
		float ring95=clamp(band87,0.,1.);
		float veins95=variation87(polar95*(12.4+ring95*1.8)+seed95);
		float crypt95=variation87(polar95*(4.15+ring95*3.4)+seed95*.54);
		float pits95=smoothstep(.18,.46,crypt95)*(1.-smoothstep(.0,.28,abs(ring95-.43)));
		float radius95=sin(42.*ring95+3.1*crypt95);
		float tissue95=1.+near87*(.23*crypt95-.23*pits95)
			+(1.-smoothstep(.17,.61,px87))*(.58*veins95+.056*radius95);
		pigment87*=tissue95;
		pigment87+=vec3(.032,.014,.003)*near87*(1.-smoothstep(.14,.61,ring95));
	}
	pigment87+=vec3(.039,.015,.002)*collarette87;
	pigment87=mix(pigment87,vec3(.013,.012,.014),.91*rim87);
	vec3 irisColor87=mix(vec3(.004,.003,.004),pigment87,smoothstep(pupil87-.12-.7*px87,pupil87+.23+.7*px87,r87));
	float corner87=smoothstep(5.1,14.4,abs(uv.x));
	float nose87=1.-smoothstep(-14.35,-10.65,uv.x*side87);
	float ducts87=corner87*(.42+.52*nose87);
	vec3 sclera87=mix(vec3(.332,.283,.252),vec3(.181,.076,.064),ducts87);
	// Capillary branching is subtle and is filtered away before it shimmers.
	float vein87=abs(sin(uv.y*1.7+.61*sin(uv.x*.79+uv.y*.8)+.92*side87));
	sclera87*=vec3(1.,.992,.98)-vec3(.012,.14,.123)*corner87*near87*(1.-smoothstep(.02,.32,vein87));
	float h89=aperture89(code89);
	float dd89=clamp(fwidth(h89),.002,.7);
	float shut89=clamp(lid,0.,1.);
	float wet89=(1.-smoothstep(.056,.39,dd89))*(1.-smoothstep(.47,.918,shut89));
	// Occlusion runs farther down the nasal wall than at the temple.
	// Follow the wet rows, not the pupil, as the gaze changes.
	float shade100=(1.-smoothstep(-11.,7.,uv.x*side87))*(.103+.053*complexion87.x);
	float top89=smoothstep(.39-shade100-.17*shut89,.978,h89);
	float lower89=1.-smoothstep(.0,.22,h89);
	vec3 globe87=mix(sclera87,irisColor87,irisMask87);
	// Shade the mucosal margin from the actual aperture, independent of
	// pupil rotation. The caruncle fills the nasal corner under either lid.
	float medial93=uv.x*side87;
	float inner93=1.-smoothstep(-13.62,-10.51,medial93);
	float pad93=1.-smoothstep(.0,.54,abs(h89-.41));
	vec3 pink93=mix(vec3(.14,.043,.033),vec3(.292,.104,.082),pad93);
	globe87=mix(globe87,pink93,inner93*(.78+.17*near87));
	float rim93=1.-smoothstep(.014,.108+.23*dd89,min(h89,1.-h89));
	globe87*=(1.-.71*top89)*(1.-.32*lower89)*(1.-.59*corner87);
	globe87*=1.-rim93*(.22+.16*shut89);
	// Thin fluid wedge along the LOWER lid. Its brightest reflection
	// traces the eye rim while passing across the independent iris.
	float medial89=uv.x*side87;
	float duct89=1.-smoothstep(.35,2.92,abs(medial89+11.61));
	float channel89=.044+.019*duct89+.056*shut89+.009*action84.y;
	float depth89=h89-channel89;
	float crest89=1.-smoothstep(.004,.036+.61*dd89,abs(depth89));
	float water89=1.-smoothstep(.019,.104+.51*dd89,abs(depth89));
	float travel89=uv.x-4.81*sight87.x-.12*look87.x;
	float breaks89=.5+.5*cos(.91*travel89+.34*sin(1.68*travel89)+.62*side87);
	float bead89=1.-smoothstep(.16,1.61+px87,abs(travel89-1.6));
	float pool89=duct89*(1.-smoothstep(.0,.38,abs(h89-.185)));
	float meniscus89=(crest89*(.041+.089*breaks89+.158*bead89)+.027*water89)*wet89;
	meniscus89*=1.-.61*corner87;
	globe87+=vec3(.82,.915,1.)*(meniscus89+.064*pool89*wet89);
	// Two softened highlights on a common curved surface. No emission.
	// The upper lid cuts them off progressively before full closure.
	vec2 sky87=uv-(vec2(1.81,1.04)+look87*.31+vec2(4.58,3.83)*sight87);
	sky87.y+=.036*sky87.x*sky87.x;
	float glint87=1.-smoothstep(.154,.774+.41*px87,length(sky87*vec2(.84,1.24)));
	float glintB87=1.-smoothstep(.054,.426+.37*px87,length(sky87+vec2(1.36,.091)));
	float film87=1.-smoothstep(.35,4.76,length(sky87*vec2(.81,1.72)));
	float lit89=(1.-.87*top89)*(1.-.83*lower89)*(1.-.8*corner87);
	float sky89=(.685*glint87+.181*glintB87+.053*film87)*lit89;
	// The reverse camera sees scenery, but direct stage lights are
	// absent from its colour buffer. Retain a small light-dependent
	// highlight on the film even when the scenery reflection is active.
	float source93=mix(sky89,lit89*(.47*glint87+.081*glintB87+.019*film87),world_gain90);
	globe87+=vec3(.93,.974,1.)*source93*mix(.14,1.,wet89)*(.29+.71*near87);
	return mix(globe87,vec3(.091,.039,.028),smoothstep(.63,.99,shut89));
}

// Displacement gradient and cavity term of a small patch of epidermis.
vec3 pit87(vec2 p87){
	vec2 cell87=floor(p87);
	float h87=seed87(cell87);
	vec2 f87=fract(p87)-.32-.36*vec2(h87,seed87(cell87+vec2(3.21,4.52)));
	f87.y*=.87;
	float z87=dot(f87,f87);
	float weight87=(.27+.73*h87)*(1.-smoothstep(.015,.083,z87));
	return vec3(-12.*f87*weight87,(1.-smoothstep(.001,.036,z87))*(.4+.6*h87));
}

#include "res://src/rendering/shaders/vermilion93.gdshaderinc"
#include "res://src/rendering/shaders/lids97.gdshaderinc"

void surface87(vec2 mm87,float front87,float zone87,vec3 viewPoint87,vec3 view87,
		inout vec3 normal87,inout float rough87,inout float shine87) {
	vec2 u87=dFdx(mm87),v87=dFdy(mm87);
	vec3 screenX97=dFdx(viewPoint87)*1000.;
	vec3 screenY97=dFdy(viewPoint87)*1000.;
	if(zone87>.64){
		wet_response89(zone87,rough87,shine87);
		return;
	}
	if(zone87<.19){
		oral_finish94(mm87,zone87,rough87,shine87);
		return;
	}
	if(zone87>.39) return;
	float span87=length(fwidth(mm87));
	float visible87=front87*(1.-smoothstep(1.24,2.85,span87));
	if(visible87<.003)return;
	float x87=abs(mm87.x),y87=mm87.y;
	float nose87=(1.-smoothstep(9.,23.,x87))*(1.-smoothstep(16.,38.,abs(y87-1.)));
	float forehead87=(1.-smoothstep(23.,55.,x87))*smoothstep(38.,62.,y87);
	float line93=y87+42.+.034*mm87.x+.0026*x87*x87;
	vec3 verm93=vermilion93(mm87,line93,span87);
	float mouth87=verm93.x;
	float oil87=.95*nose87+.55*forehead87+.73*mouth87;
	float pore87=1.-smoothstep(.22,.96,span87);
	float age87=complexion87.x;
	vec2 here87=mm87+vec2(12.37,17.1)*complexion87.y;
	vec3 grain87=pit87(here87*vec2(.91,1.04));
	vec3 detail87=pit87(mat2(vec2(1.46,1.17),vec2(-1.17,1.46))*here87);
	float fleck87=variation87(here87*.31);
	vec3 grain101=vec3(.0);
	float dry101=(1.-smoothstep(.26,.32,zone87))*smoothstep(.23,.25,zone87)*intact101(mm87,line93);
	if(dry101>.001 && span87<.49){
		vec2 axis101=normalize(vec2(1.,.51*tanh(mm87.x*.061)*cos((y87+16.)*.036)));
		grain101=dry101*relief101(here87,axis101,age87,span87);
	}
	rough87=mix(rough87,clamp(.591+.064*age87-.137*oil87+.092*fleck87+.039*pore87*grain87.z+.063*grain101.z,.35,.76),visible87);
	shine87=mix(shine87,.243+.068*oil87-.029*age87,visible87);
	if(mouth87>.001){
		float film93=verm93.z*(1.-smoothstep(-2.,1.,line93));
		float dry93=.493+.053*age87+.04*fleck87;
		float weight93=visible87*mouth87;
		rough87=mix(rough87,dry93-.094*film93+.026*verm93.y,weight93);
		shine87=mix(shine87,.179+.047*film93,weight93);
		// Avoid pinprick highlights in the deep cleft between wet lips.
		float roll94=smoothstep(.19,.235,zone87);
		shine87=mix(.02,shine87,roll94);
		rough87=mix(.63,rough87,roll94);
	}
	// Skin just outside the seam carries a softer reflection than the
	// tear meniscus. Gate by the unique rim tag and orbital position.
	float rim89=smoothstep(.29,.354,zone87)*(1.-smoothstep(14.,21.,abs(x87-42.)));
	rim89*=1.-smoothstep(4.4,8.2,abs(y87-26.));
	float wetSkin89=rim89*(1.-smoothstep(24.,28.,y87))*visible87;
	rough87=mix(rough87,.287,wetSkin89);
	shine87=mix(shine87,.293,wetSkin89);
	// Keep the dry edge and the damp inner bevel distinct. Blend only a
	// fraction of the displaced geometric normal into the smooth normal.
	float lid97=smoothstep(.253,.266,zone87)*(1.-smoothstep(12.,19.,abs(x87-42.)));
	lid97*=visible87*(1.-smoothstep(10.,16.,abs(y87-26.)));
	if(lid97>.001){
		vec3 moved97=cross(screenX97,screenY97);
		moved97*=inversesqrt(max(dot(moved97,moved97),.0000000001));
		if(dot(moved97,normal87)<0.) moved97=-moved97;
		normal87=normalize(normal87+.163*lid97*moved97);
		float band97=bell_lid97((zone87*255.-85.)/3.8)*lid97;
		rough87=mix(rough87,.32,band97*.72);
		shine87=mix(shine87,.306,band97*.67);
	}
	// Transform the narrow, inward roll from the rest chart into the
	// current skin tangent plane. Keep grazing triangles well conditioned.
	vec3 gather99=fold_detail99(mm87,span87)*visible87*(1.-mouth87);
	if(gather99.z>.00001){
		vec3 u99=cross(screenY97,normal87);
		vec3 v99=cross(normal87,screenX97);
		float jac99=dot(screenX97,u99);
		vec3 tilt99=dot(u87,gather99.xy)*u99+dot(v87,gather99.xy)*v99;
		float scale99=max(abs(jac99),max(.00001,3.1*length(tilt99)));
		normal87=normalize(normal87+tilt99*(sign(jac99)/scale99));
		rough87+=.19*gather99.z;
		shine87*=1.-.73*gather99.z;
	}
	if(pore87>.002){
		vec2 gradient87=grain87.xy*.036+detail87.xy*.038*(1.-smoothstep(.12,.39,span87));
		gradient87+=grain101.xy;
		if(mouth87>.001){
			gradient87*=1.-.68*mouth87;
			gradient87.x+=.089*mouth87*fold93(mm87,line93,span87);
		}
		float tilt87=.58+.58*age87+.32*nose87;
		vec2 screen87=vec2(dot(u87,gradient87),dot(v87,gradient87));
		screen87*=inversesqrt(max(.00001,.5*(dot(u87,u87)+dot(v87,v87))));
		vec3 slope87=vec3(screen87.x,-screen87.y,0.);
		normal87=normalize(normal87+(slope87-normal87*dot(normal87,slope87))*visible87*pore87*tilt87);
	}
}

vec3 flush87(vec3 albedo87,vec2 mm87,float seam87,float span87,float zone87,float blink87){
	float x87=abs(mm87.x),y87=mm87.y;
	float cheek87=(1.-smoothstep(9.,35.,abs(x87-47.)))*(1.-smoothstep(6.,31.,abs(y87+6.)));
	float nose87=(1.-smoothstep(7.,19.,x87))*(1.-smoothstep(5.,17.,abs(y87+11.)));
	float orbit87=(1.-smoothstep(7.,23.,abs(x87-40.)))*(1.-smoothstep(4.,15.,abs(y87-25.)));
	float lip87=vermilion93(mm87,seam87,span87).x;
	float near87=1.-smoothstep(.55,2.6,span87);
	vec2 here87=mm87+vec2(12.37,17.1)*complexion87.y;
	float patch87=variation87(here87*.135);
	float fine87=variation87(here87*.672);
	float warm87=.22*cheek87+.26*nose87+.22*lip87;
	// Pigment maps already contain blush and freckles. The additional
	// flush varies over larger areas and moves with the underlying cheek.
	float clear101=intact101(mm87,seam87)*smoothstep(.232,.25,zone87)*(1.-smoothstep(.26,.32,zone87));
	float bed101=variation87(here87*vec2(.073,.094));
	vec3 tint87=albedo87;
	tint87*=1.-(1.-lip87)*fold_detail99(mm87,span87).z;
	tint87*=1.+vec3(.146,-.046,-.074)*warm87;
	tint87*=1.+near87*(vec3(.037,.045,.054)*patch87+fine87*.028);
	tint87*=1.+clear101*near87*vec3(.046,-.016,-.025)*bed101;
	// The dark lid margin is attached to the closing skin, not the iris.
	float edge87=smoothstep(.286,.35,zone87)*orbit87;
	float upper87=smoothstep(26.,29.,y87);
	float lash87=.85+.15*sin(mm87.x*3.1+y87*.71);
	// A warm waterline gives way to dry skin over two rows. Desaturate
	// towards the lateral corner before feathering the lash roots.
	float lower93=edge87*(1.-upper87);
	tint87*=1.-edge87*mix(.16,.68,upper87)*lash87;
	tint87*=vec3(1.+.085*lower93,1.-.145*lower93,1.-.078*lower93);
	tint87+=vec3(.023,.011,.01)*lower93*(1.-blink87);
	if(near87>.01) {
		float pore87=pit87(here87*vec2(.91,1.04)).z;
		float freckles87=smoothstep(.28,.479,fine87)*complexion87.z*cheek87;
		tint87*=1.-near87*(1.-.90*lip87)*(freckles87*vec3(.11,.18,.21)+.058*pore87*(1.-smoothstep(.26,.9,span87)));
	}
	return lid_colour97(tint87,mm87,zone87,complexion87.x,complexion87.y,blink87,span87);
}
