// The film pass is opaque. Integrate the two rising wisps here, in front
// of the measured surface and only from inside the room. All units in m.
instance uniform vec3 tea_source = vec3(0.0);
instance uniform vec3 tea_air = vec3(0.0);

float tea_mist(float light, vec3 eye, vec3 surface) {
	vec3 v = surface - eye;
	vec3 rel = tea_source - eye;
	float planar_sq = dot(v.xz, v.xz);
	float k = dot(v.xz, rel.xz) / max(planar_sq, 0.00001);
	vec3 at = v * k - rel;
	if (planar_sq < 0.001 || k <= 0.0 || k >= 1.0 || at.y < -0.02 || at.y > 0.37 || dot(at.xz, at.xz) > 0.032) {
		return light;
	}
	vec2 across = normalize(vec2(-v.z, v.x));
	float twist = 0.0;
	for (int i = 0; i < 2; i++) {
		float h = clamp(at.y * 3.8, 0.0, 1.0);
		float phase = 13.0 * h - tea_air.x * 4.3 + float(i) * 2.67;
		vec2 drift = vec2(0.12, -0.041) * tea_air.y + vec2(0.048, 0.021) * tea_air.z;
		vec2 curl = vec2(sin(phase) + 0.45 * sin(1.7 * phase), cos(phase * 0.83));
		vec2 centre = drift * h * h + (0.008 + 0.012 * h) * curl;
		float dist = dot(across, at.xz - centre);
		float width = 0.0040 + h * 0.014 + 0.0016 * sin(phase + 2.8);
		twist += exp(-dist * dist / (width * width)) * (0.25 + 0.12 * cos(phase * 0.67))
				* smoothstep(0.003, 0.037, at.y) * (1.0 - smoothstep(0.05, 0.21, at.y));
	}
	float fade = smoothstep(0.0, 0.08, length(v) * (1.0 - k));
	return mix(light, max(0.86, light), twist * fade * (1.0 - smoothstep(2.0, 4.0, length(rel))));
}
