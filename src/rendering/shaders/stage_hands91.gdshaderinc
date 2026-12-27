#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"

// The interview arms and roadside figures both use Stage84.digit. Their
// vertex colours are already occupied by material masks and baked shadows.
uniform float hand_age91 = .4;
float stage_hand91(vec2 chart, vec2 phase, vec3 point, inout vec3 normal,
		inout vec3 tint, inout float finish) {
	float nail = smoothstep(.44,.84,chart.y)*smoothstep(2.26,2.50,phase.x)
			*(1.-smoothstep(3.,3.23,phase.x));
	finish = mix(.69,.37,nail);
	hand_maps91(chart,phase,hand_age91,nail,point,normal,tint,finish);
	return nail;
}
