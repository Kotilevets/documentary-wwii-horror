shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Exterior carpentry only. Horizontal boards collect more water, and
// vertical faces close to the earth darken with splashback.
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform float water;
varying vec3 world_p;
varying vec3 outward;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	outward = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec2 streak = vec2(world_p.x + 0.87 * world_p.z, world_p.y);
	vec3 stain = texture(wash, (streak * vec2(5.1, 0.74) + world_p.xz * 0.16) / 128.0).rgb;
	vec3 grain = texture(wash, 0.11 * world_p.xz + 0.19 * streak).rgb;
	float splash = 1.0 - smoothstep(0.13, 0.74, world_p.y - 0.19 * stain.b);
	float exposed = clamp(0.26 + 0.82 * outward.y + 0.45 * splash + 0.21 * stain.b, 0.0, 1.0);
	float damp = water * exposed;
	float film = damp * smoothstep(0.21, 0.74, 0.7 * stain.r + 0.3 * grain.g);
	float edge = 1.0 - abs(dot(VIEW, NORMAL));
	ALBEDO = COLOR.rgb * (1.0 - 0.29 * damp - 0.25 * film + 0.18 * (grain.b - 0.5))
			+ vec3(0.058 * film * edge * edge);
	ROUGHNESS = clamp(0.92 - 0.19 * damp - 0.54 * film, 0.25, 0.92);
	SPECULAR = 0.35 + 0.26 * film;
}
