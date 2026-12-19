shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, shadows_disabled;

// Seconds, rainfall, elapsed fraction between wind samples, sample period.
uniform vec4 rain = vec4(0.0, 0.0, 0.0, 0.45);
uniform vec4 gusts;
uniform vec2 older;
varying float strength;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 seed = INSTANCE_CUSTOM;
	float part = UV2.x;
	float period = 1.53 + 0.93 * seed.y;
	float cycle = rain.x / period + seed.x;
	float change = fract(17.351 * seed.z + floor(cycle) * 0.61803);
	float start = 0.12 + 0.20 * fract(change * 9.38);
	float age = fract(cycle) * period - start;
	float fall = sqrt((at.y - 0.006) / 4.905);
	float hit = age - fall;
	float wet = smoothstep(0.0, 0.16, rain.y - 0.84 * change * change);
	float distance_fade = 1.0 - smoothstep(6.0, 12.0, length(at - INV_VIEW_MATRIX[3].xyz));
	// Capillary runoff starts at a loose plank edge. Only the falling
	// part is blown sideways. The ring samples the wind at impact.
	float sample_phase = rain.z - max(hit, 0.0) / rain.w;
	vec2 wind = sample_phase < 0.0 ? mix(older, gusts.xy, 1.0 + sample_phase)
			: mix(gusts.xy, gusts.zw, sample_phase);
	vec2 drift = clamp(0.081 * wind, vec2(-0.15), vec2(0.15));
	vec2 initial = vec2((2.0 * seed.w - 1.0) * (0.072 + 0.07 * seed.x),
			0.10 * (fract(change * 3.37) - 0.5));
	vec2 p = UV * 2.0 - 1.0;
	float mass = (0.68 + 0.46 * seed.z) * wet * distance_fade;
	strength = mass;
	vec3 centre = at;
	vec3 size = vec3(0.0);
	if (part < 0.5) {
		// The bead hangs beneath the fascia, then accelerates. The moving
		// streak spans a short exposure rather than the whole frame.
		float t = clamp(age, 0.0, fall);
		centre.xz += (initial + drift * t) * t;
		centre.y -= 4.905 * t * t;
		float fill = smoothstep(-start, -0.018, age);
		float half_length = 0.009 + 0.063 * t;
		float length_down = min(half_length, centre.y - 0.005);
		centre.y -= 0.006 * (1.0 - smoothstep(0.0, 0.13, age));
		vec2 trail = initial + 2.0 * drift * t;
		size = INV_VIEW_MATRIX[0].xyz * (p.x * 0.0048);
		size += vec3(-0.006 * trail.x, length_down, -0.006 * trail.y) * p.y;
		size *= mass * fill * (1.0 - step(0.0, hit));
	} else {
		centre.xz += (initial + drift * fall) * fall;
		centre.y = 0.006;
		float t = clamp(hit, 0.0, 0.39);
		if (part < 3.5) {
			float angle = seed.z * 6.28 + 2.4 * part + 1.34 * change;
			float launch = 0.74 + 0.67 * fract(0.46 * part + seed.x);
			centre.xz += vec2(cos(angle), sin(angle)) * (0.39 + 0.21 * seed.y) * t;
			centre.y += t * (launch - 4.905 * t);
			float live = step(0.0, hit) * (1.0 - smoothstep(0.13, 0.204, t / launch));
			size = INV_VIEW_MATRIX[0].xyz * (0.0039 * p.x) + INV_VIEW_MATRIX[1].xyz * (0.0067 * p.y);
			size *= mass * live;
		} else {
			float spread = 0.016 + (0.41 - 0.24 * t) * t;
			size = vec3(p.x, 0.0, p.y) * spread * step(0.0, hit) * step(0.01, mass);
			strength *= 1.0 - smoothstep(0.103, 0.39, t);
			size *= 1.0 - step(0.39, hit);
		}
	}
	VERTEX = centre + size;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (UV2.x > 3.5) {
		// Broken rings, strongest towards the far rim.
		float d = length(p);
		float arc = clamp(0.64 + 0.23 * p.y + 0.17 * sin(p.x*11.0 - p.y*7.0), 0.0, 1.0);
		float edge = min(abs(d - 0.90), 0.022 + abs(d - 0.67));
		float value = strength * arc * (1.0 - smoothstep(0.006, 0.069, edge));
		if (value < 0.12) { discard; }
		ALBEDO = vec3(0.022 + 0.126 * value);
	} else {
		float offset = p.x * (1.06 + 0.27 * p.y);
		float d = offset * offset + p.y * p.y;
		if (d > 1.0) { discard; }
		float glint = (1.0 - d) * (0.81 - 0.42 * p.y + 0.19 * offset);
		ALBEDO = vec3(0.032 + strength * (0.037 + glint * 0.146));
	}
}
