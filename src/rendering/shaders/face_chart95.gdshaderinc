// One linear data texture per identity. Left tile contains calibrated
// pigment in 8-bit sRGB code values, right tile holds signed slopes and
// perceptual roughness. Fetch explicit levels on both sides of the seam.
#define FACE_CHART95
#include "res://src/rendering/shaders/skin101.gdshaderinc"

uniform sampler2D face_chart95 : filter_linear_mipmap, repeat_disable;
uniform vec2 face_layout95 = vec2(0.);

vec3 sample_chart95(vec2 mm, float width, float tile) {
	float side=face_layout95.x;
	vec2 uv=clamp(vec2(.5)+mm*vec2(1.,-1.)/192.,vec2(.045),vec2(.955));
	float lod=clamp(log2(max(1.,width*side/192.)),0.,4.);
	return textureLod(face_chart95,vec2(.5*(uv.x+tile),uv.y),lod).rgb;
}

vec3 surface95(vec2 mm, float span_mm){
	if (face_layout95.x<1.) return vec3(0.,0.,.61);
	vec3 packed95=sample_chart95(mm,span_mm,1.);
	return vec3((255.*packed95.xy-128.)/234.,packed95.z);
}

// Preserve the underlying expression, boundary of the mouth and eyelash
// roots. In shared base portraits retain the broad volumes while replacing
// high-frequency identifying marks with each person's own pigmentation.
vec3 pigment95(vec3 tint,vec3 soft_colour,vec2 mm,float seam,float span_mm,float zone,float age){
	if (face_layout95.x<1. || zone<.235 || zone>.5) return tint;
	float x=abs(mm.x);
	float mouth=(1.-smoothstep(6.,13.,abs(seam)))*(1.-smoothstep(23.,37.,x));
	float lids=(1.-smoothstep(13.,24.,abs(x-41.)))*(1.-smoothstep(4.,12.,abs(mm.y-26.4)));
	float blend=(1.-smoothstep(56.,78.,x))*(1.-smoothstep(65.,85.,abs(mm.y)));
	blend*=(1.-max(mouth,lids))*(1.-smoothstep(.26,.365,zone));
	if (blend<.001) return tint;
	vec3 raw=sample_chart95(mm,span_mm,0.);
	vec3 ratio=clamp((raw*255.+14.025)/vec3(204.025,162.025,139.025),vec3(.39),vec3(1.34));
	// sRGB power relative to the neutral colour. Restrict additional
	// attenuation at distance, where the base sheet loses high frequencies.
	vec3 glaze=pow(ratio,vec3(1.93));
	float replace_detail=face_layout95.y*(1.-smoothstep(.45,2.,span_mm));
	// Subtract the inherited skin grain only. Never blur the nostril socket.
	float clear=(1.-smoothstep(12.,23.,x))*(1.-smoothstep(4.,14.,abs(mm.y+14.)));
	vec3 common95=clamp(tint-soft_colour,vec3(-.085),vec3(.09));
	vec3 neutral=tint-.63*replace_detail*(1.-clear)*common95;
	vec3 original=max(vec3(.0),neutral)*glaze;
	float cover=intact101(mm,seam);
	if(cover>.001){
		vec3 bed=sample_chart95(mm,max(span_mm,2.4),0.);
		vec3 corrected=diffuse101(tint,soft_colour,raw,bed,age,face_layout95.y,1.-smoothstep(.72,2.8,span_mm));
		original=mix(original,corrected,cover);
	}
	return mix(tint,original,blend);
}
