shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

// The fine stalks and seed heads share each clump's bend. The grass folds
// along the passage, with its upper joints lying nearly flat under a sole.
uniform float seconds = 0.0;
varying float pressure;

void vertex() {
	vec2 root = MODEL_MATRIX[3].xz;
	vec2 push = INSTANCE_CUSTOM.xy;
	pressure = clamp(length(push), 0.0, 1.0);
	vec2 dir = push / max(0.00001, pressure);
	float angle = pressure * (0.89 + 0.62 * UV.y);
	float height = max(0.0, VERTEX.y - MODEL_MATRIX[3].y);
	float gust = 0.14 + 0.17 * sin(dot(root, vec2(0.52, -0.23)) - 1.65 * seconds);
	float ripple = sin(dot(root, vec2(1.27, 0.92)) - 3.1 * seconds);
	vec2 wind = vec2(gust + 0.07 * ripple, -0.36 * gust + 0.06 * ripple);
	float s = sin(angle);
	float c = cos(angle);
	VERTEX.xz += height * (dir * s + wind * UV.y * (1.0 - pressure));
	VERTEX.y += height * (c - 1.0);
	float along = dot(NORMAL.xz, dir);
	NORMAL.xz += dir * (along * (c - 1.0) + NORMAL.y * s);
	NORMAL.y = NORMAL.y * c - along * s;
}

void fragment() {
	// A pale dry tip catches more of the sky when it is turned over.
	float tip = smoothstep(0.56, 1.0, UV.y);
	ALBEDO = vec3(UV.x * mix(0.35, 1.15, UV.y) * (1.0 + tip * pressure * 0.34));
	EMISSION = ALBEDO * (0.058 + 0.038 * tip);
	ROUGHNESS = 0.96;
}
