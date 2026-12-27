#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"

// Signed half-floats. 0 elsewhere, -1 palm or wrist, +1..5 fingers.
// This leaves the two UV sets, blend weights and pressure channels intact.
varying vec4 palm91;

vec3 street_hand91(vec4 ink, float age, vec3 point, inout vec3 normal, inout float finish) {
	float nail = step(.5,palm91.w)*smoothstep(.6632,.6664,ink.a);
	finish = mix(.70,.37,nail);
	vec3 tint = ink.rgb;
	hand_maps91(palm91.xy,palm91.zw,age,nail,point,normal,tint,finish);
	return tint;
}

float silver_hand91(vec4 ink, float age, vec3 point, inout vec3 normal, inout float finish) {
	vec3 tint = street_hand91(vec4(ink.rrr,ink.a),age,point,normal,finish);
	return dot(tint,vec3(.27,.61,.12));
}
