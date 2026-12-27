// Calibrated to the undeformed portrait in mm. Sample only skin. The
// curved corneas, tear ducts, pupils and aperture remain independent.
uniform sampler2D cast_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cast_eyes = vec4(0.);
uniform vec4 cast_lips = vec4(0.);
#include "res://src/rendering/shaders/facial84.gdshaderinc"

#include "res://src/rendering/shaders/dermis87.gdshaderinc"

vec3 living_skin(vec3 base, vec2 mm, float front, float zone, float seam, float voice, float blink) {
	if (front < .001 || zone > .6) return base;
	if (zone>.56) return mix(vec3(.021,.012,.008),base,.12);
	float pixels87=length(fwidth(mm));
	if (cast_eyes.z<1.) return mix(base,flush87(base,mm,seam,pixels87,zone,blink),front);
	float x=abs(mm.x);
	float y=mm.y;
	float mouth=1.-smoothstep(20.,46.,x);
	float perioral=mouth*(1.-smoothstep(6.,25.,abs(seam)));
	float bridge=(1.-smoothstep(12.,35.,x))*(1.-smoothstep(7.,28.,abs(y+12.)));
	float arch=1.-smoothstep(9.,24.,abs(x-41.));
	float lash=y-26.4;
	float eyelids=(1.-smoothstep(12.,22.,abs(x-41.)))*(1.-smoothstep(5.,15.,abs(lash)));
	// Skip the photographed eye even at the extremes of lid travel. A
	// closed lid uses skin from above the lashes, never a painted pupil.
	float sample_y=mix(y,26.4+sign(lash)*(7.8+.49*abs(lash)),eyelids);
	float sx=cast_eyes.z/42.+.26*smoothstep(42.,85.,x);
	sx=mix(sx,cast_lips.z/29.,perioral);
	sx=mix(sx,1.79,bridge);
	float py=cast_eyes.y+(26.4-sample_y)*(cast_eyes.w-cast_eyes.y)/42.;
	if (sample_y>26.4) py=cast_eyes.y-(sample_y-26.4)*1.94;
	if (y < -15.6) {
		float low=mix(y+42.,seam,perioral);
		py=cast_lips.x-low*(low>0.?(cast_lips.x-cast_eyes.w)/26.4:(cast_lips.y-cast_lips.x)/46.);
	}
	vec2 cell=vec2(mod(cast_lips.w,3.),floor(cast_lips.w/3.))*418.;
	vec2 at=clamp(vec2(cast_eyes.x-mm.x*sx,py)-cell,vec2(12.),vec2(406.));
	// Avoid thin dark borders leaking from neighbouring portraits at a distance.
	vec3 tint=textureLod(cast_atlas,(cell+at)/1254.,clamp(log2(max(.01,1.5*length(fwidth(mm)))),0.,3.8)).rgb;
	float blend=front*smoothstep(-96.,-73.,y)*(1.-smoothstep(78.,96.,y));
	blend*=1.-smoothstep(63.,90.,x);
	float brow=smoothstep(32.,38.,y)*(1.-smoothstep(49.,59.,y))*(1.-smoothstep(23.,31.,abs(x-41.)));
	blend*=1.-smoothstep(.325,.49,zone)*(1.-brow);
	// A second, very small scale of skin grain breaks the too smooth
	// highlights over the bridge of the nose. Tone stays in linear light.
	float noise=variation87(mm*1.41);
	float near_detail=1.-smoothstep(.32,1.6,length(fwidth(mm)));
	tint*=vec3(1.045,.978,.862)*(.995+.057*noise*near_detail);
	// The bridge and forehead retain directional detail without baking
	// the atlas' original studio light onto a moving face.
	vec3 soft87=textureLod(cast_atlas,(cell+at)/1254.,2.65).rgb;
	vec3 fine87=clamp(tint-soft87*vec3(1.045,.978,.862),vec3(-.097),vec3(.097));
	tint+=fine87*(.34*near_detail)*(1.-eyelids);
	tint=flush87(tint,mm,seam,pixels87,zone,blink);
	float ridge87=smoothstep(.35,.47,zone)*brow;
	tint*=1.-ridge87*.034;
	float upper87=smoothstep(26.,31.,y);
	tint*=1.-eyelids*upper87*.045;
	tint*=1.-.085*eyelids*(1.-upper87)*smoothstep(9.,17.,abs(x-41.));
	tint*=1.-eyelids*(.044+.087*(1.-blink));
	float slit=1.-smoothstep(.46,1.55,abs(seam));
	float width=1.-smoothstep(14.,29.,x);
	float parted=slit*width*smoothstep(.04,.31,voice)*(1.-mouth84.x);
	tint=mix(tint,vec3(.068,.015,.012),parted);
	tint=tissue84(tint,mm,zone,seam,voice*(1.-mouth84.x));
	return mix(base,tint,blend*mix(.86,1.,brow));
}
