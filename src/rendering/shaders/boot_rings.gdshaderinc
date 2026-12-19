// The three most recent contacts fit one second even at a run.
// World XZ, age in seconds and impact energy, shared by ruts and drip lines.
uniform vec4 step_a = vec4(0.0);
uniform vec4 step_b = vec4(0.0);
uniform vec4 step_c = vec4(0.0);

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
	return bow_wave(p, step_a) + bow_wave(p, step_b) + bow_wave(p, step_c);
}
