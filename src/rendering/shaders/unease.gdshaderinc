// A second, much fainter exposure of the same view creeps in at the
// periphery. No offset of the optical axis or the marked stencil passes.
instance uniform float unease = 0.0;

float double_image(float original, vec2 uv) {
	vec2 r = (uv - 0.5) * vec2(1.33, 1.0);
	float side = smoothstep(0.15, 0.47, length(r));
	float k = smoothstep(0.06, 0.90, unease) * side;
	if (k < 0.001) {
		return original;
	}
	vec2 offset = vec2(0.015 * r.x, -0.008 + 0.018 * r.y) * k;
	float ghost = graded_luma(screen_color(clamp(uv + offset, vec2(0.001), vec2(0.999))));
	return mix(original, ghost, k * 0.32);
}

// Soot sinks between the logs, starting at the ceiling. Test the four
// planes of the first room, so the film stays off props, people and gaps.
float charred_room(float light, vec3 w) {
	bool across = abs(abs(w.z - 6.0) - 2.30) < 0.009;
	if ((!across && abs(abs(w.x) - 2.80) >= 0.009) || w.y < 0.0 || w.y > 2.72
			|| abs(w.x) > 2.81 || abs(w.z - 6.0) > 2.31) {
		return light;
	}
	float u = across ? w.x : w.z;
	vec2 p = vec2(u, w.y);
	float soot = 0.0;
	float gain = 0.54;
	vec2 scale = vec2(3.9, 0.85);
	for (int i = 0; i < 5; i++) {
		vec2 cell = floor(p * scale);
		vec2 f = fract(p * scale);
		f = f * f * (3.0 - 2.0 * f);
		soot += gain * mix(
			mix(hash12(cell), hash12(cell + vec2(1.0, 0.0)), f.x),
			mix(hash12(cell + vec2(0.0, 1.0)), hash12(cell + vec2(1.0)), f.x), f.y);
		scale *= vec2(2.42, 3.13);
		gain *= 0.51;
	}
	float drips = 0.30 * hash12(vec2(floor(u * 39.0), 3.0));
	float height = (2.70 - w.y) + 1.28 * (soot - 0.24) + drips;
	float burn = smoothstep(0.12, 1.0, unease);
	float stain = smoothstep(-0.25, 0.21, 2.38 * burn - height);
	return light * (1.0 - burn * stain * (0.78 - 0.26 * soot));
}
