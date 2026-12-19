shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// A narrow depression at the actual drip line, between wall and verge.
// The splash quads lie 4 mm above it. Discard outside the eroded lip.
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform float water;
#include "res://src/rendering/shaders/boot_rings.gdshaderinc"
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 clay = texture(wash, ground * vec2(0.083, 0.024)).rgb;
	vec3 fleck = texture(wash, ground * vec2(0.41, 0.25)).rgb;
	vec3 tint = texture(wash, ground * 0.016).rgb;
	float cap = 1.0 - smoothstep(0.38, 0.492, abs(UV.y - 0.5));
	float lip = abs(UV.x - 0.5 + 0.12 * (clay.r - 0.5));
	float spread = 0.19 + 0.09 * water + 0.18 * (clay.b - 0.5) + 0.17 * (fleck.g - 0.5);
	float depth = cap * spread - lip + 0.057 * (tint.g - 0.5);
	if (depth < 0.008 || cap < 0.01) { discard; }
	float pond = smoothstep(0.03, 0.15, depth + 0.087 * (clay.g - 0.5) + 0.23 * (tint.b - 0.5));
	float low = 1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	float sky = (0.18 + low * 0.42) * (0.24 + 0.76 * tint.r) + (clay.r - 0.5) * 0.046;
	float grit = mix(0.083, 0.044, water) * (0.63 + fleck.b + 0.28 * clay.r);
	if (pond > 0.0 && step_a.w + step_b.w + step_c.w > 0.0) {
		vec3 hit = boot_rings(ground);
		sky += hit.z * 0.18 + 0.31 * dot(hit.xy, (mat3(INV_VIEW_MATRIX) * VIEW).xz);
		NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX) * vec3(hit.x, 0.0, hit.y)) * pond * 0.34);
	}
	ALBEDO = vec3(mix(grit, max(sky, 0.032), pond * water));
	ROUGHNESS = mix(0.73, 0.26, pond * water);
	NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX) * vec3(fleck.x - 0.5, 0.0, fleck.z - 0.5))
			* mix(0.25, 0.012, pond));
}
