shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://src/player/pads88.gdshaderinc"
uniform mat4 wrist88;
varying vec3 local88;
varying vec3 outward108;
void vertex(){
	local88=(wrist88*vec4(VERTEX,1.)).xyz*1000.;
	outward108=transpose(inverse(mat3(wrist88)))*NORMAL;
}
void fragment(){
	// Inverse-transpose keeps the receiver normal in the same frame
	// as the moving capsules under mirrored and non-uniform transforms.
	vec3 normal108=outward108/max(1.e-7,length(outward108));
	vec2 shade;
	contact108(local88,normal108,-1,1.,shade);
	ALBEDO=vec3(1.)-vec3(.83,.94,1.)*shade.x;
	ALPHA=1.;
}
