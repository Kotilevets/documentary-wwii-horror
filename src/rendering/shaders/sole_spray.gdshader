shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, shadows_disabled;

// A single footfall. Each of the 28 quads carries its index in UV2.x.
// The instance origin lies on the water, with the toe pointing down -Z.
instance uniform vec3 kick = vec3(-1.0, 0.0, 0.0); // seconds, energy, seed
varying vec3 glint;
varying flat float sheet;

vec4 spray_seed(float id) {
	vec4 h = fract((id + kick.z * 41.0 + 1.0) * vec4(0.1031, 0.1479, 0.0973, 0.1193));
	h += dot(h, h.wzxy + 33.33);
	return fract((h.xxyz + h.yzzw) * h.zywx);
}

// Roll from heel to toe, pushing a thin, uneven sheet outwards. The
// lower edge hugs the water. Each region has its own time of collapse.
vec3 wave_edge(vec2 uv, float side, out vec3 crest) {
	float angle = (uv.x - 0.5) * 2.98;
	float toe = 0.5 + 0.5 * sin(angle);
	float t = max(0.0, kick.x - 0.037 * toe);
	float seed = kick.z * 72.0 + side * 4.1;
	float wave = sin(uv.x * 26.0 + seed) * 0.29 + sin(uv.x * 63.0 - seed) * 0.12;
	float thrust = sqrt(kick.y) * (1.0 + wave * 0.42);
	float arc = (0.21 + 0.79 * cos(angle)) * (0.86 + 0.27 * toe);
	float rise = max(0.0, t * (1.23 * thrust * arc - 4.905 * t));
	float curl = uv.y * (0.27 + 0.67 * uv.y) + 0.09 * sin(uv.y * 5.4);
	float spread = t * (0.46 + 0.70 * curl) * thrust;
	vec2 normal = vec2(side * cos(angle), -sin(angle) * 0.75);
	vec2 at = vec2(0.052 * normal.x, 0.132 - 0.281 * toe) + normal * spread;
	crest = vec3(wave, t, rise);
	// A paw has its own low spray and does not displace a boot-sized sheet.
	return vec3(at.x, rise * uv.y, at.y) * step(0.50, kick.y) * step(kick.x, 0.41);
}

void vertex() {
	sheet = UV2.y;
	if (sheet > 0.5) {
		vec3 crest;
		vec3 offset = wave_edge(UV, sheet * 2.0 - 3.0, crest);
		glint = crest;
		VERTEX = MODEL_MATRIX[3].xyz + mat3(MODEL_MATRIX) * offset;
	} else {
		float id = UV2.x;
		vec4 r = spray_seed(id);
		float speed = sqrt(clamp(kick.y, 0.0, 1.0));
		float side = mod(id, 2.0) * 2.0 - 1.0;
		// The heel loads first, the toe throws water slightly farther ahead.
		float toe = r.x;
		float t = kick.x - 0.036 * toe - 0.009 * r.w;
		float lift = speed * (0.61 + 0.23 * (mod(id, 7.0) + r.y));
		float flight = 2.0 * lift / 9.81;
		float age = clamp(t, 0.0, flight);
		vec3 origin = vec3(side * (0.033 + 0.012 * toe), 0.0, 0.067 - 0.17 * toe);
		vec3 launch = vec3(side * (0.44 + 1.03 * r.z), 0.0, 0.35 - 0.92 * toe - 0.22 * r.w);
		launch *= speed;
		launch.y = lift;
		vec3 gravity = vec3(0.0, -9.81, 0.0);
		mat3 basis = mat3(MODEL_MATRIX);
		vec3 centre = MODEL_MATRIX[3].xyz + basis * (origin + launch * age) + gravity * (0.5 * age * age);
		vec3 velocity = basis * launch + gravity * age;

		// Stretch only along the visible component of the instantaneous velocity.
		vec3 to_eye = INV_VIEW_MATRIX[3].xyz - centre;
		to_eye *= inversesqrt(max(dot(to_eye, to_eye), 0.000001));
		vec3 travel = velocity - to_eye * dot(velocity, to_eye);
		float projected = length(travel);
		vec3 along = projected > 0.001 ? travel / projected : INV_VIEW_MATRIX[1].xyz;
		vec3 across = cross(along, to_eye);
		float live = smoothstep(0.0, 0.011, t) * smoothstep(0.0, 0.014, flight - t);
		live *= step(r.w, 0.39 + 0.61 * kick.y) * step(kick.x, 0.53);
		float radius = (0.0017 + 0.0031 * r.y) * (0.54 + 0.46 * speed);
		vec2 p = UV * 2.0 - 1.0;
		VERTEX = centre + live * (across * p.x * radius + along * p.y * (radius + 0.0037 * projected));
		vec3 sky = normalize(vec3(0.41, 0.79, 0.53));
		glint = vec3(dot(sky, across), dot(sky, along), fract(r.x * 5.31 + r.z));
	}
}

void fragment() {
	if (sheet > 0.5) {
		float x = UV.x * 97.0 + glint.x * 4.0;
		float seam = sin(x - UV.y * 3.2);
		float edge = 0.91 + 0.062 * seam + 0.022 * sin(x * 2.71) - UV.y;
		float lace = sin(x * 1.37 + UV.y * 9.0) * sin(0.76 * x - UV.y * 8.0);
		float torn = smoothstep(0.022, 0.163, glint.y) + 0.53 * UV.y;
		if (edge < 0.0 || glint.z < 0.005 || torn > 0.97 + glint.x + 0.4 * lace + 0.29 * seam) {
			discard;
		}
		float lip = 1.0 - smoothstep(0.0, 0.075, edge);
		float reflection = smoothstep(0.55, 1.0, 0.6 * seam + 0.4 * lace);
		ALBEDO = vec3(0.042 + 0.045 * UV.y + 0.087 * reflection + lip * (0.082 + 0.12 * reflection));
	} else {
		vec2 p = UV * 2.0 - 1.0;
		p.x *= 1.02 - 0.18 * p.y;
		float d = dot(p, p);
		if (d > 1.0) { discard; }
		vec3 n = vec3(p, sqrt(max(0.0, 1.0 - d)));
		vec3 half_light = normalize(vec3(glint.xy, 1.1));
		float shine = pow(max(0.0, dot(n, half_light)), 12.0);
		// A bright upper glint and a thin inverted crescent on the far edge.
		float rim = smoothstep(0.48, 0.95, d) * clamp(0.49 - dot(p, glint.xy), 0.0, 1.0);
		float clear = smoothstep(0.18, 0.76, glint.z);
		float base = mix(0.007, 0.062, clear);
		ALBEDO = vec3(base + (0.047 + 0.19 * clear) * shine + (0.066 + 0.079 * clear) * rim);
	}
}
