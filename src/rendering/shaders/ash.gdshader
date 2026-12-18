shader_type spatial;
render_mode specular_disabled;

// The same surface is shared by all eight foundations. The outline uses
// the local footprint, while the ash deposits vary continuously in world space.
uniform sampler2D field : filter_linear_mipmap, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 earth_uv;
uniform vec2 extent;
varying vec2 world;
varying vec2 local;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	local = VERTEX.xz;
}

void fragment() {
	vec3 ash = texture(field, world * 0.018).rgb;
	vec3 chips = texture(field, world * 0.071).rgb;
	vec3 dust = texture(field, world * 0.42).rgb;
	float base = texture(earth, world * earth_uv).g;
	vec2 d = extent - abs(local);
	float mottling = 0.39*ash.r + 0.35*chips.g + 0.26*dust.r;
	float rounded = 0.24 * (1.0 - smoothstep(0.0, 0.78, max(d.x,d.y)));
	float inside = min(d.x, d.y) - rounded - 0.36 * (mottling - 0.24);
	if (inside < 0.0) {
		discard;
	}
	float crust = smoothstep(0.54, 0.76, 0.56*ash.b + 0.27*chips.r + 0.17*dust.g);
	float flecks = smoothstep(0.76, 0.94, dust.b) * (0.25 + 0.75 * chips.r);
	float burnt = base * (0.12 + 0.27*ash.g + 0.23*chips.b) + 0.059*crust + 0.085*flecks;
	ALBEDO = vec3(mix(base * 0.77, burnt, smoothstep(0.0, 0.33, inside)));
	ROUGHNESS = 0.98;
}
