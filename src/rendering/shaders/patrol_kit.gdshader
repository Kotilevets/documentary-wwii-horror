shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/chthonic_shape.gdshaderinc"
instance uniform bool feared = false;
instance uniform float patrol_wetness = 0.0;
varying vec3 cut;

void vertex() {
	cut = VERTEX;
	VERTEX = feared ? creature_vertex(VERTEX, MODEL_MATRIX, TIME) :
			dix_distort(VERTEX, MODEL_MATRIX, distortion_strength(), TIME);
}

float fibre(vec3 v) {
	vec3 q = fract(floor(v) * vec3(0.103, 0.113, 0.097));
	q += dot(q, q.zxy + 33.3);
	return fract((q.y + q.x) * q.z) - 0.5;
}

void fragment() {
	vec3 p = cut;
	float span = length(fwidth(p));
	float fine = 1.0 - smoothstep(0.00055, 0.0024, span);
	float middle = 1.0 - smoothstep(0.002, 0.008, span);
	float fleck = (fibre(p * 1390.) + 0.47*fibre(p.yzx * 2100.)) * fine;
	float grain = (fibre(p * vec3(547., 683., 479.)) + 0.38*fibre(p.zxy * 911.)) * middle;
	SPECULAR = 0.27;
	float mottled = sin(74.*p.y + 2.2*sin(39.*p.x) + 2.*sin(25.*p.z));
	float rim = 1.0 - clamp(abs(dot(VIEW, NORMAL)), 0.0, 1.0);
	float tone = COLOR.r;
	float wet = patrol_wetness;
	if (COLOR.b > 0.75) {
		tone += 0.09 * fleck + 0.052 * mottled;
		ROUGHNESS = 0.35 + 0.09 * grain - 0.08 * wet;
	} else if (COLOR.b > 0.25) {
		// Felt is rough, with a damp lower edge and a short soft nap.
		float tide = smoothstep(0.16, 0.21, -p.y + 0.009*mottled);
		tone *= 0.75 + 0.24 * fleck + 0.11 * grain + 0.041*mottled;
		SPECULAR = 0.16;
		tone *= 1.0 - 0.13 * tide - wet * (0.18 + 0.16*tide);
		tone += 0.08*rim*rim;
		ROUGHNESS = 0.95 - wet * 0.19;
	} else {
		float scuff = sin(p.y * 433.0 + 1.5*sin(p.z*95.0 + p.x*113.0));
		tone *= 1.0 + 0.14 * fleck + 0.09 * grain + 0.046 * scuff * middle + 0.05 * mottled;
		tone += 0.035*rim*rim - wet*0.058;
		ROUGHNESS = 0.67 + 0.058 * scuff * middle + 0.11 * fleck - 0.18 * wet;
		SPECULAR = 0.20;
	}
	METALLIC = COLOR.g;
	ALBEDO = vec3(tone*tone*0.82);
}
