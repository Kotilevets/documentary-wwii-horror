shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled;

// Seconds, rainfall, retained water, progress from intact to open deck.
uniform vec4 weather;
varying float silver;
varying float sheet;
const float G = 9.81;
const float GROUND = 0.006;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 seed = INSTANCE_CUSTOM;
	vec3 right_axis = INV_VIEW_MATRIX[0].xyz;
	vec3 up_axis = INV_VIEW_MATRIX[1].xyz;
	vec2 p = UV * 2.0 - 1.0;
	float part = UV2.x;
	float distance_fade = 1.0 - smoothstep(13.0, 23.0, length(at - INV_VIEW_MATRIX[3].xyz));
	float flow = weather.y * (0.50 + 0.50 * weather.z);
	float rate = distance_fade * smoothstep(0.0, 0.18, flow);
	// A strip follows the pitch right to the broken lip, below the next course.
	sheet = 0.0;
	if (seed.w > 0.4 && seed.w < 0.6) {
		sheet = 1.0;
		float fill = rate * smoothstep(0.0, 0.18, weather.w) * (1.0 - step(0.5, part));
		float width = (0.016 + 0.059 * UV.y) * fill * seed.y * (0.38 + flow);
		vec3 slope = normalize(vec3(-3.78, 1.307, 0.0));
		VERTEX = at + slope * (UV.y * seed.z) + vec3(0.0, 0.0, p.x * width);
		silver = seed.x;
	} else {
		bool jet = seed.w > 0.8;
		float period = jet ? 1.5 : 1.87 + 1.65 * seed.y;
		float cycle = weather.x / period + seed.x;
		float variation = fract(17.37 * seed.z + floor(cycle) * 0.61803);
		float age = fract(cycle) * period - (jet ? 0.012 : 0.23);
		float speed = jet ? 0.273 + 0.108 * variation : 0.073 + 0.115 * variation;
		float down = jet ? speed * 0.346 : 0.0;
		float flight = (sqrt(down * down + 2.0 * G * (at.y - GROUND)) - down) / G;
		float hit = age - flight;
		float t = clamp(age, 0.0, flight);
		// During the changeover the first water takes a second to reach
		// the ground. Drops already in flight from a loose tile can finish.
		float front = smoothstep(0.84 * t, 0.84 * t + 0.13, weather.w);
		float shape = 0.73 + 0.32 * seed.z;
		if (jet) {
			rate *= front * smoothstep(0.0, 0.25, flow - 0.65 * variation * variation);
			shape *= seed.y * (0.55 + 0.45 * flow);
		} else {
			rate *= smoothstep(0.0, 0.21, flow - 0.82 * variation);
			if (seed.w > 0.1) { rate *= 1.0 - front; }
		}
		float width = rate * shape;
		silver = (0.65 + 0.42 * variation) * rate;
		vec2 drift = vec2(speed, 0.185 * (fract(variation*3.93) - 0.5));
		vec3 centre = at + vec3(drift.x, -down - 0.5 * G * t, drift.y) * t;
		vec3 offset = vec3(0.0);
		if (part < 0.5) {
			// A moving segment lengthens as the stream accelerates and
			// thins. Clamp both ends against the lip and ground.
			float fill = smoothstep(jet ? -0.012 : -0.23, 0.0, age);
			float exposure = jet ? mix(0.028,0.0085,smoothstep(0.25,1.0,t)) : 0.006;
			float span = exposure * (down + G*t) * (0.66 + 0.52*variation) + 0.009;
			float top = min(span, at.y - centre.y + 0.003);
			float bottom = min(span, max(0.0, centre.y - GROUND));
			float dy = mix(-bottom, top, UV.y);
			float radius = jet ? mix(0.012,0.0043,sqrt(t)) : 0.0038;
			offset = right_axis * (p.x * width * radius);
			offset += vec3(-drift.x, max(0.52, down + G*t), -drift.y) * (dy / max(0.52, down + G*t));
			offset *= fill * (1.0 - step(0.0, hit));
		} else {
			centre.y = GROUND;
			float age_after = clamp(hit, 0.0, 0.33);
			if (part < 2.5) {
				float azimuth = variation * 6.283 + part * 2.41;
				float launch = 0.67 + 0.70 * fract(seed.x + 0.43 * part);
				float live = step(0.0, hit) * (1.0 - smoothstep(0.145, 0.203, age_after / launch));
				centre.xz += vec2(cos(azimuth), sin(azimuth)) * (0.30 + seed.z * 0.35) * age_after;
				centre.y += age_after * (launch - 0.5 * G * age_after);
				offset = (right_axis * (p.x * 0.0048) + up_axis * (p.y * 0.0095)) * width * live;
			} else {
				float landing = length((centre.xz-vec2(-5.39,-97.62))*vec2(1.6,1.0));
				float live = step(0.0, hit) * (1.0 - step(0.33, hit)) * step(0.54, variation)
					* (1.0 - smoothstep(0.23,0.39,landing)) * smoothstep(0.45,0.92,weather.z);
				silver *= (1.0 - smoothstep(0.06, 0.33, age_after)) * weather.z;
				offset = vec3(p.x, 0.0, p.y) * (0.009 + 0.35 * age_after) * live * step(0.01, width);
			}
		}
		VERTEX = centre + offset;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (sheet > 0.5) {
		float moving = UV.y * (1.0 + 1.8*silver) + weather.x * 2.6 + silver * 18.0;
		float line = p.x + 0.18 * sin(moving * 2.0 + UV.y * 13.0);
		float folds = sin(moving * 5.1 + line * 10.0) * sin(moving * 1.8 - line * 13.0);
		if (abs(line) > 0.70 + folds * 0.17) { discard; }
		ALBEDO = vec3(0.055 + 0.049 * folds + 0.15 * smoothstep(0.45, 0.69, abs(line)));
	} else if (UV2.x > 2.5) {
		float d = abs(length(p) - 0.87);
		float glint = silver * (0.66 + 0.27 * sin(p.x*7.0 - p.y*3.0));
		if (d > 0.071 * glint || glint < 0.16) { discard; }
		ALBEDO = vec3(0.042 + 0.19 * glint);
	} else {
		float bead = sin(17.0*p.y+silver*34.0) * sin(7.5*p.y-silver*5.0);
		float edge = p.x * p.x * (1.16 + 0.33 * p.y + 0.51 * bead) + p.y * p.y;
		if (edge > 1.0) { discard; }
		float glint = (1.0 - edge) * (0.86 - 0.41 * p.y + 0.21 * p.x);
		ALBEDO = vec3(0.025 + silver * (0.035 + (0.17+0.12*bead) * glint));
	}
}
