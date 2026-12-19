shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The same two clocks as the boy's prints. The sign of w mirrors a right
// footprint, its magnitude selects boot (1), forepaw (2) or hind paw (3).
uniform vec2 elapsed = vec2(0.0);
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
varying vec2 mark_cm;
varying flat vec3 state;
varying flat vec3 load_info; // retained water, force, accumulated rain

void vertex() {
	vec2 age = max(elapsed - INSTANCE_CUSTOM.xy, vec2(0.0));
	float wear = age.x / 90.0 + age.y / 24.0;
	float kind = abs(INSTANCE_CUSTOM.w);
	state = vec3(wear, INSTANCE_CUSTOM.z, kind);
	load_info = vec3(COLOR.rg, age.y);
	// The same plane for every print. Limit overdraw on the smaller tracks.
	if (kind > 1.5) {
		VERTEX.xz *= vec2(0.62, 0.34);
	}
	mark_cm = VERTEX.xz * vec2(sign(INSTANCE_CUSTOM.w), 1.0) * 100.0;
	if (wear >= 1.0 || kind < 0.5) {
		VERTEX = vec3(0.0);
	}
}

// Positive distances are inside the impression. The toe points towards -Z.
float rounded_block(vec2 p, vec2 half_size, float corner) {
	vec2 q = abs(p) - half_size + corner;
	return corner - length(max(q, vec2(0.0))) - min(max(q.x, q.y), 0.0);
}

// Signed edge, local depth from nails or heel iron, raised lip around it.
vec3 boot(vec2 p, float aa) {
	float arch = smoothstep(-6.2, 3.35, p.y);
	float toe = 1.0 - smoothstep(-13.0, -6.4, p.y);
	vec2 front = vec2(p.x - 1.29 * arch + 0.44 * toe, p.y + 5.53);
	front.y += front.x * (0.18 * arch - 0.073 * toe);
	float ball = rounded_block(front, vec2(5.41 - 2.59 * arch - 0.43 * toe, 8.86),
			mix(4.46, 1.52, smoothstep(-6.5, -2.0, p.y)));
	vec2 block = vec2(p.x - 0.29, p.y - 10.49 + 0.044 * p.x);
	float heel = rounded_block(block, vec2(4.25, 3.91),
			mix(0.73, 3.83, smoothstep(-1.85, 0.17, block.y)));

	// Staggered rows of small hobnails. A continuous horseshoe-shaped
	// groove at the heel is still visible once individual pits fall away.
	vec2 grid = vec2(p.x - 0.064 * p.y, p.y + 0.037 * p.x * p.x) / vec2(1.92, 1.66);
	grid.x += 0.5 * mod(floor(grid.y), 2.0);
	float studs = length((fract(grid) - 0.5) * vec2(1.92, 1.66));
	float at_nail = smoothstep(0.23, 0.58, ball) * (1.0 - smoothstep(0.20, 0.53, aa));
	float iron = abs(heel - 0.55);
	float at_iron = smoothstep(-3.64, -3.09, block.y) * (1.0 - smoothstep(0.35, 0.65, aa));
	float cut = at_nail * (1.0 - smoothstep(0.23 - aa, 0.36 + aa, studs))
			+ at_iron * (1.0 - smoothstep(0.12 - aa, 0.25 + aa, iron));
	float lip = at_nail * (1.0 - smoothstep(0.03, 0.16 + aa, abs(studs - 0.41)))
			+ at_iron * (1.0 - smoothstep(0.03, 0.15 + aa, abs(iron - 0.32)));
	return vec3(max(ball, heel), cut, lip);
}

// A rounded pad and a separate tapered puncture just beyond it.
float digit_mark(vec2 d, float lean, float width) {
	d.x += lean * d.y;
	float pad = width - length(d * vec2(1.0, width / 1.19));
	float point = clamp((-d.y - 1.40) / 0.77, 0.0, 1.0);
	float nail = min(0.19 - 0.16 * point - abs(d.x + 0.054 * point),
			min(-1.40 - d.y, d.y + 2.17));
	return max(pad, nail);
}

float paw(vec2 p, bool hind) {
	// Narrower rear track. Four toes, with the two leading digits close
	// together, and open diagonal channels either side of the main pad.
	if (hind) {
		p /= vec2(0.855, 0.91);
	}
	float outer = max(digit_mark(p - vec2(-3.03, -0.58), 0.30, 0.84),
			digit_mark(p - vec2(3.07, -0.41), -0.32, 0.82));
	float middle = max(digit_mark(p - vec2(-1.09, -2.17), 0.082, 0.90),
			digit_mark(p - vec2(1.04, -2.31), -0.068, 0.91));
	vec2 q = p - vec2(0.075, 2.37);
	q.y -= 0.029 * q.x;
	float palm = 1.77 - length(q * vec2(1.03, q.y < 0.0 ? 0.94 : 1.52));
	vec2 rear = vec2(abs(q.x) - 1.04, q.y - 0.64);
	float lobes = 1.34 - length(rear * vec2(1.0, 1.085));
	float join = max(0.0, 0.72 - abs(palm - lobes));
	float main_pad = max(palm, lobes) + join * join / 2.88;
	return max(max(outer, middle), main_pad);
}

void fragment() {
	vec2 p = mark_cm;
	float wear = state.x;
	bool dog = state.z > 1.5;
	vec2 seed = vec2(0.81, 0.37) * state.y;
	vec3 clay = texture(wash, seed + p * (0.50 / 128.0)).rgb;
	vec3 clod = texture(wash, seed.yx + p * (1.39 / 128.0)).rgb;
	vec3 grit = texture(wash, seed + p * (4.72 / 128.0)).rgb;
	float aa = clamp(0.45 * length(fwidth(p)), 0.03, 0.66);
	vec3 shape;
	if (dog) {
		shape = vec3(paw(p, state.z > 2.5), 0.0, 0.0);
	} else {
		shape = boot(p, aa);
	}
	float scale = dog ? 0.33 : 1.0;
	float chip = 0.44 * (clay.r - 0.5) + 0.56 * (clod.b - 0.5) + 0.35 * (grit.g - 0.5);
	float edge = shape.x + chip * scale * (1.0 + 1.35 * wear);
	float pressure = smoothstep(-0.2 * scale, 0.78 * scale + aa, edge);
	float rim = (1.0 - smoothstep(0.02, 0.41 * scale + aa, abs(edge + 0.12 * scale)))
			* smoothstep(0.12, 0.77, clod.r + 0.25 * (grit.r - 0.5));
	float pit = shape.y * (0.52 + 0.48 * clay.g);
	float ridge = shape.z * (0.39 + 0.61 * clod.r);
	// Water first removes broken edges, claws and loose grains. The heel
	// and central pads hold water longer than the surrounding soil.
	float deep = smoothstep(0.04, 2.67 * scale, edge);
	float survive = 0.08 + 0.38 * deep + 0.26 * clay.g + 0.31 * clod.g + 0.19 * grit.b;
	float relief = 1.0 - smoothstep(0.10, 0.96, wear);
	// A wet boot sheds water into the heel and stud holes. Rain slowly
	// fills dry hollows too. The lip crumbles before the water disappears.
	float film = 0.0;
	if (!dog) {
		float heel = smoothstep(6.7, 9.0, p.y);
		float depth = 0.32 * deep + 0.50 * pit + 0.20 * heel
				+ 0.43 * (clay.r - 0.5) + 0.07 * load_info.g - 0.24 * ridge;
		float fill = max(load_info.r, 0.78 * smoothstep(0.1, 4.2, load_info.b));
		film = smoothstep(0.87, 1.07 + aa * 0.18, depth + 0.68 * fill) * pressure
				* smoothstep(0.0, 0.36, fill) * relief;
		rim *= 0.45 + load_info.g;
	}
	float height = relief * ((0.0016 * rim - 0.0039 * pressure) * (dog ? 0.62 : 1.0)
			- 0.0028 * pit + 0.001 * ridge + 0.00076 * (grit.b - 0.5));
	height = mix(height, -0.0018 + 0.00006 * clod.g, film);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 across = cross(dy, NORMAL);
	vec3 along = cross(NORMAL, dx);
	float area = dot(dx, across);
	vec3 slope = (across * dFdx(height) + along * dFdy(height)) * sign(area) / max(abs(area), 0.00000001);
	if (wear >= min(1.0, survive) || edge < -scale * (0.16 + 0.43 * clod.r + 0.13 * grit.b)) {
		discard;
	}
	NORMAL = normalize(NORMAL - 0.77 * slope);
	float mud = 0.154 + 0.086 * clod.r + 0.036 * (grit.b - 0.5);
	float compact = 0.061 + 0.052 * clay.b + 0.038 * grit.r;
	float dark = mix(mud, compact, pressure) * (1.0 - 0.68 * pit);
	float earth = mix(mud, dark + 0.088 * rim + 0.114 * ridge, relief);
	float sky = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(mix(earth, 0.037 + 0.27 * sky + 0.036 * clay.g, film));
	ROUGHNESS = mix(0.79 - 0.27 * pressure * relief + 0.06 * (grit.g - 0.5), 0.14, film);
	SPECULAR = 0.24 + 0.34 * film;
	AO = 1.0 - 0.15 * pressure * relief;
}
