// Three player contacts and five separate contacts for nearby patrols.
// World XZ, age in seconds and impact energy, shared by ruts and drip lines.
uniform vec4 step_a = vec4(0.0);
uniform vec4 step_b = vec4(0.0);
uniform vec4 step_c = vec4(0.0);
uniform vec4 step_d = vec4(0.0);
uniform vec4 step_e = vec4(0.0);
uniform vec4 step_f = vec4(0.0);
uniform vec4 step_g = vec4(0.0);
uniform vec4 step_h = vec4(0.0);

bool active_rings() {
	return step_a.w + step_b.w + step_c.w + step_d.w + step_e.w + step_f.w + step_g.w + step_h.w > 0.0;
}

vec3 bow_wave(vec2 p, vec4 hit) {
	vec2 d = p - hit.xy;
	float r2 = dot(d,d);
	if (hit.w <= 0.0 || r2 > 0.64) { return vec3(0.0); }
	float r = sqrt(r2 + d.x * d.x * 0.23) + 0.0025 * sin(48.0 * d.x + 17.0 * d.y);
	float t = hit.z;
	float front = (0.055 + t * (0.91 - 0.21*t)) * (0.72 + 0.28*hit.w);
	float x = (r - front) / (0.041 + t * 0.046);
	float band = (1.0 - smoothstep(0.0, 0.62, x)) * smoothstep(-2.39, -0.07, x);
	band *= hit.w * (1.0 - smoothstep(0.04, 0.93, t)) * smoothstep(0.01, 0.08, r);
	float phase = x * 5.86;
	return vec3(d / max(0.001, r) * sin(phase), cos(phase)) * band * 0.84;
}

vec3 boot_rings(vec2 p) {
	return bow_wave(p, step_a) + bow_wave(p, step_b) + bow_wave(p, step_c)
			+ bow_wave(p, step_d) + bow_wave(p, step_e) + bow_wave(p, step_f)
			+ bow_wave(p, step_g) + bow_wave(p, step_h);
}
