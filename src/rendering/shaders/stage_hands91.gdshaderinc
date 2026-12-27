#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"

// The interview arms and roadside figures both use Stage84.digit. Their
// vertex colours are already occupied by material masks and baked shadows.
uniform float hand_age91 = .4;
float stage_hand91(vec2 chart, vec2 phase, vec3 point, inout vec3 normal,
		inout vec3 tint, inout float finish) {
	float arc92 = abs(chart.x)/(phase.y>4.5?.785:.744);
	float root92 = 2.343+.123*arc92*arc92;
	float rim92 = 3.087-.076*arc92*arc92;
	float nail = smoothstep(.0,.32,chart.y)*(1.-smoothstep(.91,1.09,arc92));
	nail *= smoothstep(root92-.04,root92+.04,phase.x)*(1.-smoothstep(rim92-.04,rim92+.04,phase.x));
	finish = mix(.69,.37,nail);
	hand_maps91(chart,phase,hand_age91,nail,point,normal,tint,finish);
	return nail;
}
