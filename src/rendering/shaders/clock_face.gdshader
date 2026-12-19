// Mesh radius 110 mm. The cylinder cap faces local +Y, local Z points down.
shader_type spatial;
uniform float unease : hint_range(0.0, 1.0) = 0.0;
varying vec2 dial;

void vertex() {
	dial = VERTEX.xz / 0.11;
}

float stroke(float dist, float edge, float soft) {
	return 1.0 - smoothstep(edge - soft, edge + soft, abs(dist));
}

// The fibres of the dial draw thin strands away from the printed marks.
// The trail grows with the pose, so it withdraws along exactly the same line.
float rivulet(vec2 p, vec2 mark, float reach, float width, float soft) {
	vec2 d = p - mark;
	float end_y = reach * unease;
	float along = clamp(d.y, 0.0, end_y);
	d.x += along * (0.007 * sin(19.0 * along + mark.x * 17.0) - 0.017 * mark.x);
	float wick = along / reach;
	float neck = width * (1.0 - 0.65 * wick + 0.11 * sin(83.0 * d.y));
	float strand = length(vec2(d.x, (d.y - along) * 0.29)) - neck;
	float bleed = 1.0 - smoothstep(-soft, soft + 0.016, strand);
	float stain = 1.0 - smoothstep(-soft, soft, strand);
	return mix(stain, bleed, 0.36) * (1.0 - 0.31 * pow(wick, 4.0));
}

void fragment() {
	float rim = length(dial);
	float blur = clamp(fwidth(rim) * 0.7, 0.002, 0.12);
	// The bezel stays rigid. The printing slips downhill in uneven folds,
	// more at the top than at six, where the long hand comes to rest.
	vec2 p = dial;
	if (unease > 0.0) {
		float sag = unease * (0.073 + 0.046 * cos(8.0 * dial.x) + 0.020 * sin(16.0 * dial.x));
		p.y = (dial.y - sag) / (1.0 - sag);
		p.x *= 1.0 + 0.025 * unease * (1.0 - abs(p.y));
	}
	float r = length(p);
	float angle = atan(p.x, -p.y + 0.00001);
	float dents = fract(sin(dot(floor(dial * 186.0), vec2(27.4, 59.2))) * 2452.5);
	float tone = 0.54 - 0.15 * rim * rim + 0.042 * dents;
	float fine = stroke(sin(30.0 * angle) / 30.0, 0.005, blur)
			* smoothstep(0.82, 0.84, r) * (1.0 - smoothstep(0.89, 0.90, r));
	float hour = stroke(sin(6.0 * angle) / 6.0, 0.022 + 0.002 * unease, blur)
			* smoothstep(0.69, 0.71, r) * (1.0 - smoothstep(0.88, 0.90, r));
	float rings = max(stroke(rim - 0.93, 0.016, blur), stroke(r - 0.63, 0.005, blur));
	float ink = max(max(hour, rings), fine * (1.0 - smoothstep(0.01, 0.042, blur)));
	if (unease > 0.0) {
		float fibre = fract(sin(dot(floor(dial * vec2(235.0, 79.0)), vec2(53.3, 18.9))) * 1726.4);
		vec2 paper = p + vec2(0.009 * (dents - 0.5) + 0.006 * (fibre - 0.5), 0.016 * (fibre - 0.5));
		float runs = rivulet(paper, vec2(-0.777, 0.0), 0.16, 0.010, blur);
		runs = max(runs, rivulet(paper, vec2(-0.694, -0.401), 0.68, 0.017, blur));
		runs = max(runs, rivulet(paper, vec2(-0.653, -0.378), 0.24, 0.006, blur));
		runs = max(runs, rivulet(paper, vec2(-0.401, -0.694), 0.34, 0.012, blur));
		runs = max(runs, rivulet(paper, vec2(0.011, -0.776), 0.29, 0.009, blur));
		runs = max(runs, rivulet(paper, vec2(0.386, -0.669), 0.89, 0.016, blur));
		runs = max(runs, rivulet(paper, vec2(0.414, -0.708), 0.39, 0.007, blur));
		runs = max(runs, rivulet(paper, vec2(0.707, -0.408), 0.47, 0.013, blur));
		runs = max(runs, rivulet(paper, vec2(0.797, 0.0), 0.095, 0.011, blur));
		runs *= 0.72 + 0.13 * fibre + 0.10 * dents;
		ink = max(ink, runs * smoothstep(0.06, 0.34, unease));
	}
	tone = mix(tone, 0.013, ink);
	tone = mix(tone, 0.045, smoothstep(0.955, 0.99, rim));
	ALBEDO = vec3(tone);
	ROUGHNESS = 0.92;
}
