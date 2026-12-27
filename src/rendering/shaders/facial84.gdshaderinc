// Four speech controls and four independent expression controls.
// Mouth: lip seal, pucker/spread, lower-lip bite, tongue tip.
// Face: smile, concern, eyebrow raise, left/right balance.
uniform vec4 mouth84 = vec4(0.);
uniform vec4 action84 = vec4(0.);

uniform vec3 complexion87 = vec3(.38,0.,.35);
#include "res://src/rendering/shaders/tissue88.gdshaderinc"

// Coordinates in the undeformed head. The same field moves the continuous
// skull, its eyelid loops, brows, cheeks and both lips. Return metres.
vec3 muscles84(vec2 p84, float open84, float shut84, float alert84) {
	float x84=abs(p84.x);
	float y84=p84.y;
	float side84=sign(p84.x);
	float pull84=action84.x;
	float worry84=max(action84.y,.68*alert84);
	float bias84=side84*action84.w;
	float raise84=action84.z+.26*bias84;
	float inner84=1.-smoothstep(15.,54.,x84);
	float bridge84=1.-smoothstep(5.,20.,x84);
	float forehead84=smoothstep(30.,42.,y84)*(1.-smoothstep(49.,76.,y84));
	float brow84=forehead84*(1.-smoothstep(52.,72.,x84));
	float brow_end84=smoothstep(19.,48.,x84)*(1.-smoothstep(52.,72.,x84));
	float orbit84=(1.-smoothstep(7.,24.,abs(x84-41.)));
	float cheek84=(1.-smoothstep(6.,33.,abs(y84+5.)))*smoothstep(12.,42.,x84)*(1.-smoothstep(48.,78.,x84));
	float wing84=(1.-smoothstep(2.,11.,abs(y84+13.)))*(1.-smoothstep(3.,11.,abs(x84-14.)));
	float masseter84=smoothstep(37.,62.,x84)*(1.-smoothstep(4.,38.,abs(y84+43.)));
	float up84=1.68*pull84+.71*open84+.34*bias84;
	vec3 d84=vec3(0.);
	// The inner and outer brow move in opposition under stress.
	d84.y=brow84*(4.8*raise84+3.45*inner84*worry84-2.25*worry84*brow_end84-.91*shut84);
	d84.x=-side84*2.52*worry84*inner84*brow84;
	d84.z=-.92*forehead84*bridge84*worry84;
	d84.y+=cheek84*up84;
	d84.z-=cheek84*(up84+.75*worry84);
	d84.x+=side84*(wing84*(.93*open84+.66*worry84)+masseter84*(1.72*worry84+1.23*mouth84.x));
	d84.z-=wing84*(.69*open84+.32*worry84);
	// The lower lid follows the cheek without reopening a closed blink.
	d84.y+=orbit84*smoothstep(8.,20.,y84)*(1.-smoothstep(21.,27.,y84))*up84*.43*(1.-shut84);
	float gap84=y84+42.+.034*p84.x+.0026*x84*x84;
	float band84=1.-smoothstep(5.,19.,abs(gap84));
	float lips84=(1.-smoothstep(17.,36.,x84))*band84;
	float lower84=1.-smoothstep(-2.,1.,gap84);
	float corner84=smoothstep(6.,32.,x84)*(1.-smoothstep(32.,53.,x84))*band84;
	float chin84=(1.-smoothstep(-73.,-41.,y84))*(1.-smoothstep(25.,60.,x84))*smoothstep(-110.,-81.,y84);
	// Corner pull and cheek raise are coupled, but independent of speech.
	d84.y+=corner84*(5.1*pull84-2.74*worry84+1.17*bias84);
	d84.x+=side84*corner84*(2.88*pull84+.75*bias84);
	d84.z+=corner84*pull84*1.35;
	d84.x-=lips84*p84.x*(.139*mouth84.y+.041*mouth84.x);
	d84.y+=lips84*lower84*mouth84.z*2.35;
	d84.z+=lips84*(2.47*lower84*mouth84.z-3.68*mouth84.y-.93*mouth84.x);
	// Round from the corners, not only the lip centre. Keep the centre
	// of a high vowel open, with the upper lip just ahead of the lower.
	float purse86=max(mouth84.y,0.)*(1.-mouth84.x);
	float spread86=max(-mouth84.y,0.)*(1.-mouth84.x);
	float rim86=(1.-smoothstep(3.,11.,abs(gap84)))*(1.-smoothstep(12.,27.,x84));
	d84.x+=side84*corner84*(1.68*spread86-2.86*purse86);
	d84.y+=corner84*(.83*spread86-.62*purse86);
	d84.z-=rim86*(1.95-.85*lower84)*purse86;
	d84.y+=rim86*(.54*mouth84.z*(1.-lower84)+.35*lower84*spread86);
	// The chin rolls back around the jaw joint on open vowels.
	d84.z+=chin84*(1.61*open84*open84-.94*worry84);
	d84.y+=chin84*(1.17*mouth84.x+.75*worry84);
	return d84*.001+cushion88(p84,open84,shut84,worry84);
}

vec3 tissue84(vec3 rgb84, vec2 p84, float z84, float seam84, float open84) {
	float x84=abs(p84.x);
	float y84=p84.y;
	float near84=1.-smoothstep(.41,2.1,length(fwidth(p84)));
	float concern84=action84.y;
	float eye84=x84-41.;
	float crease84=abs(y84-57.-.003*eye84*eye84-1.63*action84.z);
	float brow84=(1.-smoothstep(.36,1.36,crease84))*(1.-smoothstep(17.,31.,abs(eye84)));
	float knit84=(1.-smoothstep(.55,2.1,abs(x84-6.-.13*(y84-40.))))*(1.-smoothstep(3.,15.,abs(y84-44.)));
	float fold84=(1.-smoothstep(.7,3.8,abs(x84-15.+y84*.495)))*(1.-smoothstep(5.,25.,abs(y84+33.)));
	rgb84*=1.-near84*(.235*concern84*knit84+.21*brow84*abs(action84.z)+.23*fold84*max(.0,action84.x));
	if(z84>=.244) return rgb84;
	// Inset lip loops form a curved aperture. The upper teeth stay high,
	// with a softer shadow on either side. The tongue moves independently.
	float amount84=smoothstep(.03,.24,open84)*(1.-smoothstep(.07,.24,z84))*(1.-smoothstep(14.,29.,x84));
	float arch84=seam84-.0012*x84*x84;
	float dental84=smoothstep(.02,.31,arch84+.16*mouth84.z)*(1.-smoothstep(.59,.87,arch84));
	float teeth86=max(.0,-mouth84.y)*mouth84.w*(1.-smoothstep(.19,.42,open84));
	float bite84=mix(.28,.92,max(max(mouth84.z,teeth86),smoothstep(.22,.74,open84)));
	float notch84=abs(fract(p84.x/7.9+.015)-.5);
	float shine84=.95-.28*smoothstep(.38,.5,notch84)*near84;
	vec3 gum84=vec3(.035,.007,.006);
	float tip84=(1.-smoothstep(.04,.44,abs(arch84+.47-.38*mouth84.w)))*(1.-smoothstep(9.,19.,x84));
	gum84=mix(gum84,vec3(.27,.061,.045),tip84*(.17+.77*mouth84.w));
	gum84=mix(gum84,vec3(.57,.489,.38)*shine84,dental84*bite84*(1.-smoothstep(12.,24.,x84)));
	return mix(rgb84,gum84,amount84);
}
