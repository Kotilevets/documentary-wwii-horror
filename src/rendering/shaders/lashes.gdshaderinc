// Time from the pausable weather, exposure, crosswind. Every bead slides
// along the fringe. Eye centre, coloured marks and the HUD stay clear.
instance uniform vec4 lashes = vec4(0.0);

float wet_lashes(float value, vec2 uv, float aspect) {
	float x = min(uv.x, 1.0 - uv.x);
	if (x > 0.19 && uv.y > 0.14) { return value; }
	bool top = x > 0.19;
	float lane = top ? uv.x : uv.y;
	float id = floor(lane * 5.0) + (top ? 10.0 : (uv.x > 0.5 ? 5.0 : 0.0));
	float tick = lashes.x * (0.26 + 0.25 * hash12(vec2(id, 29.0))) + id * 1.731;
	float life = fract(tick);
	float opacity = smoothstep(0.0, 0.13, life) * (1.0 - smoothstep(0.6, 1.0, life));
	vec2 key = vec2(id, floor(tick));
	float a = hash12(key + 0.227);
	float b = hash12(key + 1.71);
	if (hash12(key + 3.78) < 0.37) { return value; }
	float along = (floor(lane * 5.0) + 0.18 + 0.52 * a) * 0.2;
	float drift = life * life * (0.023 + 0.037 * b);
	float across = 0.023 + 0.112 * b;
	vec2 centre = top ? vec2(along, 0.017 + 0.044 * b) :
			vec2(uv.x < 0.5 ? across : 1.0 - across, along);
	centre += vec2(lashes.z * 0.07, 1.0) * drift;
	float radius = 0.007 + 0.015 * hash12(key + 7.59);
	vec2 d = (uv - centre) * vec2(aspect, 0.94 - life * 0.31) / radius;
	d.x *= 1.0 - 0.19 * d.y;
	float r = length(d);
	if (r > 1.21) { return value; }
	float fade = top ? smoothstep(0.19, 0.235, x) : 1.0 - smoothstep(0.148, 0.188, x);
	float inside = 1.0 - smoothstep(0.62, 1.16, r);
	vec2 shift = d * vec2(1.0/aspect, 1.0) * radius * (1.35 - r * 0.68);
	float lens = graded_luma(screen_color(clamp(uv - shift, vec2(0.002), vec2(0.998))));
	float rim = 1.0 - smoothstep(0.02, 0.28, abs(r - 0.87));
	float glint = 1.0 - smoothstep(0.0, 0.34, length(d + vec2(0.26, 0.46)));
	float bead = mix(value, lens * (0.84 + 0.24*d.y), inside);
	bead += glint*0.095 + rim*(0.05*d.y - 0.24*value);
	return mix(value, max(0.0, bead), opacity * lashes.y * fade);
}
