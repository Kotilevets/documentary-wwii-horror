#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"
#include "res://src/rendering/shaders/palm106.gdshaderinc"
#include "res://src/rendering/shaders/nail107.gdshaderinc"

// Signed half-floats. 0 elsewhere, -1 palm or wrist, +1..5 fingers.
// This leaves the two UV sets, blend weights and pressure channels intact.
varying vec4 palm91;
varying vec4 seat106;
// x: pad compression after fitting, y: joint recruitment.
varying vec2 touch107;

vec3 street_hand91(vec4 ink, float age, vec3 point, inout vec3 normal, inout float finish) {
	vec4 plateShape107=plate107(palm91.xy,palm91.zw,hand_seed91,false);
	float nail=palm91.w>.5?cover107(plateShape107,palm91.y):.0;
	finish = mix(.70,.37,nail);
	vec3 tint = ink.rgb;
	hand_maps91(palm91.xy,palm91.zw,age,nail,point,normal,tint,finish);
	if(palm91.w<-.5){
		palm_surface106(palm91.xz*vec2(36.,104.),palm91.y,seat106.xyz,
			hand_seed91+.47*sign(seat106.w),age,abs(seat106.w),point,normal,tint,finish);
	}
	if(palm91.w>.5){
		digit_surface107(palm91.xy,palm91.zw,plateShape107,nail,touch107,age,hand_seed91,
				.38,point,normal,tint,finish);
	}
	return tint;
}

float silver_hand91(vec4 ink, float age, vec3 point, inout vec3 normal, inout float finish) {
	vec3 tint = street_hand91(vec4(ink.rrr,ink.a),age,point,normal,finish);
	return dot(tint,vec3(.27,.61,.12));
}
