shader_type sky;
render_mode disable_fog;

// Directions, not screen coordinates. The moon stays in line with the real
// light source as the camera moves. Fixed clouds cannot flicker on pause.
uniform sampler2D cloud_map : repeat_enable, filter_linear_mipmap;
uniform vec3 moon_dir;
uniform vec2 weather;
uniform float horizon;

float cloud(vec2 p) {
	vec2 uv = p * 0.0078125 + weather;
	vec2 warp = texture(cloud_map, uv * 0.41).rg - 0.5;
	uv += 0.012 * warp;
	vec3 mass = texture(cloud_map, uv).rgb;
	vec3 roll = texture(cloud_map, uv * 2.43 + 0.24).rgb;
	vec3 wisps = texture(cloud_map, uv * 5.13 + 0.68).rgb;
	return (mass.r * 0.44 + roll.b * 0.29 + wisps.g * 0.16
			+ texture(cloud_map, uv * 12.0).r * 0.08
			+ texture(cloud_map, uv * 24.0).b * 0.03);
}

void sky() {
	vec3 v = EYEDIR;
	float y = max(v.y, 0.0);
	float low = exp(-y * 5.6);
	float gap = distance(v, moon_dir);
	float halo = exp(-gap * 5.1);
	vec2 sheet = (mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * v.xz)
			* vec2(3.2, 6.7) / (y + 0.16);
	float weathering = cloud(sheet);
	float veil = smoothstep(0.33, 0.72, weathering);
	float grey = mix(0.006, horizon, low);
	grey += (0.012 + 0.065 * halo) * (1.0 - low) * (1.0 - veil);
	grey += (1.0 - low) * (0.003 + 0.027 * halo) * smoothstep(0.44, 0.63, weathering);
	grey += (0.16 * exp(-gap * 22.0) + 0.029 * halo) * (1.0 - 0.61 * veil);
	float moon = 1.0 - smoothstep(0.0105, 0.0123, gap);
	grey += moon * (0.80 - 0.38 * veil);
	// Keep the low horizon luminous without leaking a bright sky onto
	// metal in enclosed rooms through the environment reflection map.
	if (AT_CUBEMAP_PASS) {
		grey = min(grey, 0.085) * 0.34;
	}
	COLOR = vec3(grey);
}
