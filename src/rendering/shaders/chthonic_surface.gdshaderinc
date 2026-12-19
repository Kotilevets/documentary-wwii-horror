// Both surfaces use the same instance slots and the same pausable clock.
// UV.x stores material IDs, UV.y follows a strand. Fetch the undeformed
// coordinates so grain, cracks and fibres remain attached to animated skin.
#include "res://src/rendering/shaders/chthonic_shape.gdshaderinc"

instance uniform float role = 0.0;
instance uniform vec4 secondary = vec4(0.0);
instance uniform float patrol_wetness = 0.0;
uniform sampler2D bind_map : filter_nearest, repeat_disable;
uniform sampler2D field : filter_linear_mipmap, repeat_enable;
varying vec3 bind_point;

vec3 bind_at(int index) {
	return texelFetch(bind_map, ivec2(index % 128, index / 128), 0).xyz;
}

vec3 pores(vec2 point) {
	return texture(field, point / 128.0).rgb;
}

// A small outward movement shared by hide, sternum and ribs. Stay clear
// of the head, feet, arm joints and the original vertical ceiling constraint.
vec3 posed(vec3 position, vec3 origin, mat4 model) {
	vec3 p = creature_vertex(position, model, secondary.x);
	float chest = smoothstep(1.02, 1.28, origin.y) * (1.0 - smoothstep(1.39, 1.53, origin.y));
	chest *= 1.0 - smoothstep(0.205, 0.276, abs(origin.x));
	p.xz += vec2(origin.x, origin.z + 0.036) * chest * secondary.y / max(length(model[0].xyz), 0.001);
	return p;
}

// Screen-space surface gradient, bounded on near-tangent triangles.
// h is a physical height in metres. The source fields use mipmaps.
vec3 weathered_normal(vec3 n, vec3 pos, float h, float weight) {
	vec3 u = dFdx(pos);
	vec3 v = dFdy(pos);
	vec3 a = cross(v, n);
	vec3 b = cross(n, u);
	float det = dot(u, a);
	vec3 slope = (dFdx(h)*a + dFdy(h)*b) * sign(det) / max(abs(det), 0.00000001);
	slope /= max(1.0, length(slope)*2.8);
	return normalize(n - slope*weight);
}
