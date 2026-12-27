shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://src/rendering/shaders/hair84.gdshaderinc"
#include "res://src/rendering/shaders/locks85.gdshaderinc"
instance uniform vec3 lock85=vec3(0.);

void vertex(){
	VERTEX+=lock85*lock_weight85(COLOR.a);
}

void fragment(){
	// The mirror has its own unlit space. Preserve the direction and
	// greyscale transfer function of the fixed key on reflected_face.
	vec3 pigment101=strand_pigment(COLOR.rgb,UV,VERTEX,NORMAL);
	float key101=max(dot(NORMAL,normalize(vec3(-.77,.42,.34))),0.);
	float rim101=max(dot(NORMAL,normalize(vec3(.9,.4,-.5))),0.);
	float shade101=pigment101.r*(.54+.79*key101+.55*rim101)+.053*rim101;
	ALBEDO=vec3(pow(clamp(shade101,.02,.9),2.2));
}
