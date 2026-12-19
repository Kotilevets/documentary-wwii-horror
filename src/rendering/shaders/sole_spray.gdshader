shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, shadows_disabled;

// A single footfall. Each of the 28 quads carries its index in UV2.x.
// The instance origin lies on the water, with the toe pointing down -Z.
instance uniform vec3 kick = vec3(-1.0, 0.0, 0.0); // seconds, energy, seed
varying vec3 glint;

vec4 spray_seed(float id) {
	vec4 h = fract((id + kick.z * 41.0 + 1.0) * vec4(0.1031, 0.1479, 0.0973, 0.1193));
	h += dot(h, h.wzxy + 33.33);
	return fract((h.xxyz + h.yzzw) * h.zywx);
}

void vertex() {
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

void fragment() {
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
