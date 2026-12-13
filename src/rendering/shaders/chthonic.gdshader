shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/chthonic_shape.gdshaderinc"

instance uniform float role = 0.0;
varying vec3 rest_pos;

void vertex() {
	rest_pos = VERTEX;
	VERTEX = creature_vertex(VERTEX, MODEL_MATRIX, TIME);
}

void fragment() {
	float id = round(UV.x);
	float t = UV.y;
	float c = COLOR.r;
	float ridges = sin(190.0 * rest_pos.x + 3.2 * sin(27.0 * rest_pos.y)
			+ 1.7 * sin(57.0 * rest_pos.z));
	float pits = fract(sin(dot(floor(rest_pos * 530.0), vec3(12.99, 67.23, 18.37))) * 3195.17);
	float patina = (0.84 + 0.105 * ridges + 0.15 * pits);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	vec3 light = vec3(0.0);
	if (id == 1.0) {
		// Bleached, striated bone. The masked patrol wears paler porcelain.
		c *= (role > 1.5 ? 1.45 : 1.0);
		light = vec3(0.020 * c);
	} else if (id == 3.0) {
		light = vec3(1.35 + 0.14 * sin(TIME * 2.4));
	} else if (id == 4.0) {
		// The field patrol has a brighter metal rib collar.
		c *= (role > 0.5 && role < 1.5 ? 1.72 : 1.0);
	} else if (id == 5.0) {
		c *= 0.5 + 0.55 * t;
	}
	ALBEDO = vec3(c * patina) * vec3(1.0, 0.975, 0.935);
	METALLIC = id == 6.0 ? 0.63 : 0.04;
	ROUGHNESS = clamp(0.73 + pits * 0.2 - 0.12 * ridges, 0.4, 1.0);
	EMISSION = light + vec3(0.005 * rim) * step(0.02, c);
}

