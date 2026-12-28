shader_type spatial;
#include "res://src/player/pads88.gdshaderinc"
uniform mat4 intoHand109;
uniform float pull109 = .0;
varying vec3 weave109;
varying vec2 load109;

void vertex(){
	weave109=VERTEX*1000.;
	load109=vec2(.0);
	if(pull109>.0){
		vec3 point=(intoHand109*vec4(VERTEX,1.)).xyz*1000.;
		vec3 normal109=normalize(transpose(inverse(mat3(intoHand109)))*NORMAL);
		vec2 shade;
		vec4 hit=contact108(point,normal109,-1,1.,shade);
		float facing=smoothstep(.04,.77,-dot(normal109,hit.xyz));
		float centre=1.-smoothstep(-2.,4.7,hit.w);
		float rim=smoothstep(.0,4.,hit.w)*(1.-smoothstep(4.,8.,hit.w));
		// Move in the radial plane only. During winding the axial mesh
		// scale can be as low as .08, while the weave stays attached.
		float press=facing*pull109;
		VERTEX.xy+=normalize(VERTEX.xy)*(.00039*rim-.00148*centre)*press;
		NORMAL=normalize(mix(NORMAL,normalize(transpose(mat3(intoHand109))*-hit.xyz),.32*press*centre));
		load109=vec2(shade.x*pull109,centre*press);
	}
}

void fragment(){
	vec2 grid=vec2(weave109.z,atan(weave109.y,weave109.x)*40.);
	float fade=1.-smoothstep(.32,1.35,length(fwidth(weave109)));
	vec2 phase=sin(grid*vec2(5.43,6.52));
	float yarn=phase.x*phase.y+.27*phase.y;
	float fiber=.083*yarn*fade;
	ALBEDO=vec3(1.,.977,.92)*(COLOR.r+fiber)*(1.-.72*load109.x-.084*load109.y);
	ROUGHNESS=.94-.14*load109.y;
	SPECULAR=.19;
}
