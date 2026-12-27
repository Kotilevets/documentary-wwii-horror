shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://src/player/pads88.gdshaderinc"
uniform mat4 wrist88;
varying vec3 local88;
void vertex(){
	local88=(wrist88*vec4(VERTEX,1.)).xyz*1000.;
}
void fragment(){
	float gap=neighbours88(local88,-1).w;
	// Contact core and broad penumbra on the actual material underneath.
	float shade=.38*(1.-smoothstep(-.4,4.1,gap))+.205*(1.-smoothstep(.0,12.,gap));
	ALBEDO=vec3(1.)-vec3(.93,1.,1.)*shade;
	ALPHA=1.;
}
