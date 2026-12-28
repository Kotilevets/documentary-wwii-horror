#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"
#include "res://src/rendering/shaders/palm106.gdshaderinc"
#include "res://src/rendering/shaders/nail107.gdshaderinc"

// The interview arms and roadside figures both use Stage84.digit. Their
// vertex colours are already occupied by material masks and baked shadows.
uniform float hand_age91 = .4;
uniform vec3 rest_grip106=vec3(.26,.32,.28);
void stage_palm106(inout vec3 p,vec3 n,vec2 chart,vec2 phase){
	if(phase.y<-.5){
		p+=n*(.001*palm_mm106(vec2(chart.x*36.,phase.x*104.),chart.y,
			rest_grip106,hand_seed91,hand_age91,.58));
	}
}
float stage_hand91(vec2 chart, vec2 phase, vec3 point, inout vec3 normal,
		inout vec3 tint, inout float finish) {
	vec4 plateShape107=plate107(chart,phase,hand_seed91,false);
	float nail=phase.y>.5?cover107(plateShape107,chart.y):.0;
	finish = mix(.69,.37,nail);
	hand_maps91(chart,phase,hand_age91,nail,point,normal,tint,finish);
	if(phase.y<-.5){
		palm_surface106(vec2(chart.x*36.,phase.x*104.),chart.y,rest_grip106,
			hand_seed91,hand_age91,.58,point,normal,tint,finish);
	}
	if(phase.y>.5){
		digit_surface107(chart,phase,plateShape107,nail,rest_grip106.zy,hand_age91,
				hand_seed91,.32,point,normal,tint,finish);
	}
	return nail;
}
