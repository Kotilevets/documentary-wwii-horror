shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D image : source_color, filter_linear, repeat_disable;
uniform bool has_image = false;
uniform float print_amount = 0.0;

float grain(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031,0.11369,0.13787));
	h += dot(h, h.yzx + 19.19);
	return fract((h.x + h.y) * h.z);
}

float old(vec2 p) {
	vec2 cell = floor(p);
	vec2 r = fract(p);
	r = r * r * (3.0 - 2.0 * r);
	return mix(
		mix(grain(cell), grain(cell + vec2(1.0,0.0)), r.x),
		mix(grain(cell + vec2(0.0,1.0)), grain(cell + vec2(1.0)), r.x), r.y);
}

float finger(vec2 p, vec2 a, vec2 b, float radius) {
	vec2 v = b - a;
	float t = clamp(dot(p - a, v) / dot(v, v), 0.0, 1.0);
	return length(p - a - t * v) - radius * (1.0 - 0.23 * t + 0.08 * cos(15.0 * t));
}

// A hand against the other side of the glass, centre first, then fingertips.
float mark(vec2 p) {
	p = mat2(vec2(0.97, -0.24), vec2(0.24, 0.97)) * p;
	float d = (length(p * vec2(1.0, 0.87)) - 0.049);
	d = min(d, finger(p, vec2(-0.027,0.008), vec2(-0.085,0.040), 0.014));
	d = min(d, finger(p, vec2(-0.030,0.031), vec2(-0.047,0.119), 0.011));
	d = min(d, finger(p, vec2(-0.009,0.035), vec2(-0.008,0.132), 0.011));
	d = min(d, finger(p, vec2(0.012,0.032), vec2(0.028,0.122), 0.0105));
	d = min(d, finger(p, vec2(0.032,0.024), vec2(0.062,0.094), 0.009));
	return d;
}

void fragment() {
	vec2 at = UV * vec2(0.474,0.632);
	float ox = old(at * 27.0);
	float dust = old(at * 178.0);
	float grit = grain(floor(at * 980.0));
	float age = 0.42 * ox + 0.32 * dust + 0.26 * grit;
	vec2 edge = min(UV, 1.0 - UV);
	float bevel = min(edge.x * 0.75, edge.y);
	float tar = 1.0 - smoothstep(0.016, 0.036, bevel + 0.32 * (age - 0.30));
	vec2 uv = UV + (vec2(old(at * 8.0), old(at * 8.0 + 26.0)) - 0.5) * 0.009;
	float tone = 0.14;
	if (has_image) {
		tone = 0.055 + 0.83 * pow(max(texture(image, uv).r, 0.0), 0.4545);
	}
	tone += (age - 0.5) * 0.078 + 0.038 * (1.0 - UV.y);
	if (print_amount > 0.0) {
		vec2 p = vec2(at.x - 0.364, 0.268 - at.y) * 1.15;
		float contact = mark(p) + 0.018 * (age - 0.51);
		float k = print_amount * smoothstep(-0.07, 0.07, print_amount * 0.19 - length(p));
		float breath = exp(-79.0 * dot(p, p));
		float stain = 1.0 - smoothstep(-0.006, 0.004, contact);
		float crease = exp(-pow(abs(p.y - 0.009 - p.x * 0.23 + 3.0 * p.x * p.x) * 430.0, 2.0));
		float gap = 1.0 - smoothstep(0.005, 0.024, length(p * vec2(0.72, 1.3)));
		float ridge = old(vec2(p.x * 114.0, p.y * 670.0 + ox * 7.0));
		float gum = clamp(0.94 - 0.42 * crease - 0.70 * gap + 0.55 * (age - 0.50), 0.0, 1.0);
		float fog = mix(tone, 0.39 + 0.10 * age, breath * 0.45);
		float press = mix(0.048, fog, 0.14 + 0.28 * ridge + 0.13 * dust);
		tone = mix(tone, mix(fog, press, stain * gum), k);
	}
	float bevel_light = 1.0 - smoothstep(0.0, 0.004, abs(bevel - 0.008));
	tone = mix(tone, 0.045 + 0.14 * grit, tar) + bevel_light * (0.04 + 0.08 * dust);
	ALBEDO = vec3(pow(clamp(tone, 0.01, 0.82), 2.2));
}
