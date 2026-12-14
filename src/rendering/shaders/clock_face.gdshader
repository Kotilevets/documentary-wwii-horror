// Mesh radius 110 mm. The cylinder cap faces local +Y, local Z points down.
shader_type spatial;
varying vec2 dial;

void vertex() {
	dial = VERTEX.xz / 0.11;
}

float stroke(float dist, float edge, float soft) {
	return 1.0 - smoothstep(edge - soft, edge + soft, abs(dist));
}

void fragment() {
	float r = length(dial);
	float blur = clamp(fwidth(r) * 0.7, 0.002, 0.12);
	float angle = atan(dial.x, -dial.y + 0.00001);
	float dents = fract(sin(dot(floor(dial * 186.0), vec2(27.4, 59.2))) * 2452.5);
	float tone = 0.54 - 0.15 * r * r + 0.042 * dents;
	float fine = stroke(sin(30.0 * angle) / 30.0, 0.005, blur)
			* smoothstep(0.82, 0.84, r) * (1.0 - smoothstep(0.89, 0.90, r));
	float hour = stroke(sin(6.0 * angle) / 6.0, 0.022, blur)
			* smoothstep(0.69, 0.71, r) * (1.0 - smoothstep(0.88, 0.90, r));
	float rings = max(stroke(r - 0.93, 0.016, blur), stroke(r - 0.63, 0.005, blur));
	float ink = max(max(hour, rings), fine * (1.0 - smoothstep(0.01, 0.042, blur)));
	tone = mix(tone, 0.013, ink);
	tone = mix(tone, 0.045, smoothstep(0.955, 0.99, r));
	ALBEDO = vec3(tone);
	ROUGHNESS = 0.92;
}
