shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled;

// Shared tile in world space. Only invisible edges wrap around the viewer.
// Each instance is a single drop, stretched along its own velocity. Opaque
// triangles participate in the ordinary depth and photographic passes.
uniform float seconds;
uniform float strength;
uniform vec2 wind;
uniform vec4 house;
uniform vec4 neighbour;
uniform vec4 barn;
uniform bool garrison = false;
varying float silver;
const float SPAN = 29.0;

bool covered(vec3 p, vec4 roof, float eave, float lift, vec2 drift) {
	vec2 offset = p.xz - roof.xy;
	// Follow the drop back to the eave too. A gust must not carry it
	// back into the yard after the roof has intercepted its trajectory.
	vec2 above = offset - drift * max(0.0, eave - p.y);
	vec2 edge = min(abs(offset), abs(above));
	float top = eave + lift * (1.0 - edge.x / roof.z);
	return edge.x < roof.z && edge.y < roof.w && p.y < top + 0.075;
}

// Layout in Act III. Test the nearest barracks in the western row.
bool garrison_cover(vec3 p, vec2 drift) {
	if (p.z > 0.0) {
		return covered(p,vec4(0.0,8.0,3.0,4.4),2.7,0.0,drift);
	}
	if (p.z > -40.0 || p.z < -104.0) { return false; }
	if (p.x > 10.0 && p.z < -70.0) {
		float edge = 2.20 + 0.35 * clamp((-74.64-p.z)/2.36,0.0,1.0);
		if (covered(p,vec4(15.0,-75.82,2.12,1.18),edge,0.0,drift)
				|| covered(p,vec4(15.0,-78.5,2.0,1.5),2.6,0.0,drift)) { return true; }
	}
	if (p.x < 0.0) {
		float z = -52.0 - 10.0 * clamp(round((-52.0-p.z)/10.0),0.0,3.0);
		return covered(p,vec4(-9.0,z,2.8,3.2),3.0,1.6,drift)
			|| covered(p,vec4(-9.5,-95.0,3.78,4.28),5.053,1.307,drift)
			|| covered(p,vec4(-4.2,-46.5,0.9,0.9),2.3,0.0,drift);
	}
	return covered(p,vec4(6.5,p.z < -70.0 ? -88.0 : -52.0,2.8,3.2),3.0,1.6,drift);
}

void vertex() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec4 r = INSTANCE_CUSTOM;
	float speed = 5.3 + 3.8 * r.y;
	float age = r.x + seconds * speed / 10.0;
	float y = (1.0 - fract(age)) * 10.0;
	// A new launch point each time this particle starts over.
	vec2 seed = MODEL_MATRIX[3].xz + fract(floor(age) * vec2(0.75488, 0.56984)
			+ r.w * vec2(3.13, 5.41)) * 11.0;
	vec2 drift = wind * (0.85 + 0.31 * r.z) / speed;
	vec2 travel = seed + drift * (6.0 - y);
	vec2 xz = eye.xz + mod(travel - eye.xz + SPAN * 0.5, SPAN) - SPAN * 0.5;
	vec3 centre = vec3(xz.x, y, xz.y);
	vec3 rel = centre - eye;
	float d = length(rel);
	float amount = smoothstep(r.z * 0.96, r.z * 0.96 + 0.08, strength);
	amount *= smoothstep(0.48, 1.94, d) * (1.0 - smoothstep(8.7, 14.3, d));
	amount *= smoothstep(0.04, 0.20, y) * (1.0 - smoothstep(7.5, 9.9, y));
	if (garrison ? garrison_cover(centre, drift) :
			(covered(centre, house, 2.8, 1.70, drift)
			|| covered(centre, neighbour, 2.8, 1.50, drift)
			|| covered(centre, barn, 3.49, 1.28, drift))) {
		amount = 0.0;
	}
	vec3 speed_dir = vec3(drift.x, -1.0, drift.y);
	vec3 across = cross(speed_dir, rel);
	across *= inversesqrt(max(dot(across, across), 0.00001));
	float width = min(0.0105, 0.002 + d * 0.00091) * (0.58 + 0.66 * r.w);
	float trace = speed * (0.006 + 0.011 * r.w);
	VERTEX = centre + amount * (speed_dir * (0.5 - UV.y) * trace + across * (UV.x - 0.5) * width);
	silver = mix(0.048, 0.105, r.w * r.w) * (1.0 - smoothstep(6.5, 15.0, d) * 0.28);
	if (garrison) { silver *= 1.35 + 0.68 * r.x; }
}

void fragment() {
	float tail = 0.48 + 0.52 * smoothstep(0.0, 0.84, UV.y);
	ALBEDO = vec3(tail * silver);
}
