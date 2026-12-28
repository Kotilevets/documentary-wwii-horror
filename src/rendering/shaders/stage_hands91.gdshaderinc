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
	if(phase.y>.5){
		// Paired flexion creases follow each joint across its soft side.
		float line105=phase.x+.051*chart.x*chart.x+.015*sin(phase.y*2.7+chart.x*3.1);
		float gap105=min(abs(line105-.96),abs(line105-1.97));
		float filter105=max(.019,.63*fwidth(line105));
		float fold105=1.-smoothstep(.0,filter105,gap105);
		fold105+=.63*(1.-smoothstep(.0,filter105,abs(gap105-.077)));
		fold105*=smoothstep(.14,.86,-chart.y)*(1.-smoothstep(.048,.22,filter105));
		tint*=1.-vec3(.09,.134,.15)*fold105;
		finish+=.033*fold105;
	}
	return nail;
}
