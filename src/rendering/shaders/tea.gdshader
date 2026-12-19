shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec3 draft = vec3(0.0);
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

void fragment() {
	// Reflected window breaks into rings after the blow. The liquid
	// meniscus stays attached to the enamel all round the rim.
	float r = length(point);
	float wave = r * 366.0 - draft.x * 17.0;
	float tilt = dot(point, vec2(-0.74, 0.67));
	float wake = draft.z * (0.008 * sin(wave) + 0.005 * sin(wave * 0.68 + 55.0 * tilt));
	float rim = smoothstep(0.042, 0.051, r);
	float line = point.y + point.x * 0.54 + wake + 0.013 * VIEW.y;
	float shine = 1.0 - smoothstep(0.002, 0.006, abs(line - 0.008));
	float frame = 1.0 - smoothstep(0.0005, 0.002, abs(point.x + wake + 0.003));
	float room = (1.0 - smoothstep(0.015, 0.024, abs(line))) * (1.0 - frame);
	float l = 0.009 + 0.035 * room + shine * 0.086 + rim * 0.044;
	ALBEDO = vec3(l);
}
