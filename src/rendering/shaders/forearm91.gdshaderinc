#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"

// The brush and elbow pivots each use their own bind-space millimetres.
// Reflect only the proximal dorsal strip across the arm. No palmar lines,
// knuckle peaks, pads or nail plates above the cuff.
uniform float arm_age91 = .18;
void forearm91(vec3 mm, vec3 point, inout vec3 normal, inout vec3 tint, inout float finish) {
	float across = .88*sin(.027*mm.x+.024*mm.z+.31*sin(.046*mm.y));
	float wrist = .261+.173*sin(.055*mm.y-.025*mm.x+.018*mm.z);
	hand_maps91(vec2(across,1.),vec2(wrist,-1.),arm_age91,0.,point,normal,tint,finish);
}
