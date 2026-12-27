// Millimetres in the unposed face. Shared by the street rig, staged
// portrait, mirror and patrol. No TIME dependency, including cutscene seeks.
uniform vec4 living88 = vec4(0.);
uniform vec3 follow88 = vec3(0.);
uniform vec4 groom88 = vec4(0.); // stubble, moustache, silver, brow density
#include "res://src/rendering/shaders/support94.gdshaderinc"

float roll88(float x, float width) {
	float k=x/width;
	return 1./(1.+k*k);
}

// Couple adjacent patches of soft tissue. The lip line and lid seam keep
// their own animation. Negative Z is forward in the head's local basis.
vec3 cushion88(vec2 p, float jaw, float shutter, float strain) {
	float x=abs(p.x), y=p.y;
	float side=sign(p.x);
	float release=follow88.z-jaw*.62;
	float squeeze=clamp(.65*mouth84.x+.58*follow88.x+.29*strain,0.,1.);
	float roundness=.65*follow88.y+.35*mouth84.y;
	float smile=action84.x+.21*side*action84.w;
	float raise=max(0.,smile)+.39*jaw+.14*strain;
	float rest=living88.w*(1.-jaw);
	vec3 d=vec3(0.);
	if(y<18.) {
		float cheek=smoothstep(14.,42.,x)*(1.-smoothstep(54.,79.,x));
		float upper=cheek*roll88(y+6.,17.)*(1.-smoothstep(7.,17.,y));
		float mid=cheek*roll88(y+31.,18.);
		float lower=cheek*roll88(y+56.,16.);
		float fold=x-17.+.51*(y+15.)+3.1*smile;
		float ribbon=roll88(fold,4.4)*roll88(y+27.,15.)*smoothstep(5.,15.,x);
		float chin=(1.-smoothstep(18.,43.,x))*roll88(y+66.,11.)*(1.-smoothstep(-57.,-51.,y));
		float muscle=roll88(x-56.,12.)*roll88(y+49.,19.);
		float pressure=.57*squeeze+.52*roundness+.12*rest;
		float travel=(.79*jaw+1.29*release)*(1.-.38*squeeze);
		// Inward pull at the furrow pushes the cheek up and out. Below
		// the cheekbone, stretched tissue loses volume to the jawline.
		d.x+=side*(upper*(pressure+.75*raise)+mid*(.42*pressure-.76*travel)+muscle*.83*squeeze);
		d.y+=upper*(1.71*raise+.64*shutter+.31*pressure)+mid*(smile-1.42*travel)-lower*travel;
		d.z+=upper*(-1.86*raise-.74*shutter-.97*pressure)+mid*(1.09*travel-pressure);
		d.z+=ribbon*(.45*strain+.95*raise+.4*roundness)-muscle*1.41*squeeze;
		d.y+=chin*(1.22*squeeze-1.64*release);
		d.z-=chin*(1.43*squeeze+.45*roundness-.52*travel);
		float wing=roll88(x-14.,5.1)*roll88(y+12.,5.3);
		d.x+=side*.43*wing*(rest+.49*jaw);
		d.y+=.36*wing*rest;
		d*=smoothstep(-109.,-82.,y)*(1.-smoothstep(10.,17.,y));
	}
	float outer=roll88(x-62.,8.)*roll88(y-23.,7.)*smoothstep(56.,65.,x);
	d.y+=outer*(shutter+raise)*.83;
	d.z-=outer*(.68*shutter+.27*raise);
	return (d+soft_offset94(p))*.001;
}

vec2 target88(vec2 aim, float lid) {
	float hold=(1.-smoothstep(.28,.92,lid))*(1.-.68*smoothstep(2.2,5.,length(aim)));
	return aim+living88.xy*hold;
}
