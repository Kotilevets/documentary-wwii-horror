shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Vertex positions in the horizontal stamp are in metres, toe towards -Z.
// Two independent clocks let an existing trail survive a break in the rain.
uniform vec2 elapsed = vec2(0.0);
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
varying vec2 sole_cm;
varying vec2 state;

void vertex() {
	vec2 age = max(elapsed - INSTANCE_CUSTOM.xy, vec2(0.0));
	float wear = age.x / 90.0 + age.y / 24.0;
	state = vec2(wear, INSTANCE_CUSTOM.z);
	sole_cm = VERTEX.xz * vec2(INSTANCE_CUSTOM.w, 1.0) * 100.0;
	if (wear >= 1.0 || abs(INSTANCE_CUSTOM.w) < 0.5) {
		VERTEX = vec3(0.0);
	}
}

// Positive on the pressed side of the edge. All distances in centimetres.
float stamp(vec2 p, vec2 half_size, float corner) {
	vec2 q = abs(p) - half_size + corner;
	return corner - length(max(q, vec2(0.0))) - min(max(q.x, q.y), 0.0);
}

void fragment() {
	vec2 p = sole_cm;
	float wear = state.x;
	vec2 seed = vec2(0.81, 0.37) * state.y;
	vec3 clay = texture(wash, seed + p * (0.50 / 128.0)).rgb;
	vec3 clod = texture(wash, seed.yx + p * (1.39 / 128.0)).rgb;
	vec3 grit = texture(wash, seed + p * (4.72 / 128.0)).rgb;
	float aa = clamp(0.45 * length(fwidth(p)), 0.03, 0.66);

	// Under the arch, the inner edge lifts first. The broad ball narrows
	// towards the big toe. The heel block is more rounded at the back.
	float arch = smoothstep(-5.3, 4.1, p.y);
	float toe = 1.0 - smoothstep(-12.0, -6.0, p.y);
	vec2 front = vec2(p.x - 0.94 * arch + 0.56 * toe, p.y + 4.5);
	front.y += front.x * (0.12 * arch - 0.055 * toe);
	float ball = stamp(front, vec2(4.81 - 1.97 * arch - 0.41 * toe, 8.67),
			mix(3.90, 0.88, smoothstep(-6.0, -2.0, p.y)));
	vec2 block = vec2(p.x - 0.21, p.y - 9.54 + 0.064 * p.x);
	float heel = stamp(block, vec2(3.64, 3.55), mix(0.76, 3.42, smoothstep(-1.6, 0.4, block.y)));
	float mark = max(ball, heel);
	float chip = 0.44 * (clay.r - 0.5) + 0.56 * (clod.b - 0.5) + 0.35 * (grit.g - 0.5);
	float edge = mark + chip * (1.0 + 1.35 * wear);

	// Worn crosswise ribs, weak under the ball and almost gone at the
	// toe. The rising edge of each rib and a few clumps catch moonlight.
	float row = p.y + 0.11 * p.x + 0.022 * p.x * p.x + 0.13 * clay.b;
	float cut = abs(fract(row / 1.51) - 0.5) * 1.51;
	float ribs = (1.0 - smoothstep(0.028, 0.19 + aa, cut))
			* (1.0 - smoothstep(0.19, 0.53, aa)) * smoothstep(0.2, 0.82, edge);
	ribs *= smoothstep(0.15, 0.84, clay.g + 0.26 * (clod.r - 0.5)) * (1.0 - 0.88 * toe);
	float pressure = smoothstep(-0.2, 0.78 + aa, edge);
	float rim = (1.0 - smoothstep(0.02, 0.41 + aa, abs(edge + 0.12)))
			* smoothstep(0.12, 0.77, clod.r + 0.25 * (grit.r - 0.5));

	// Water breaks up the weak waist, lip and rub marks before the
	// deeper impressions. Fixed noise avoids moving the surviving grains.
	float deep = smoothstep(0.04, 2.67, edge) * (1.0 - 0.42 * arch * step(heel, ball));
	float survive = 0.08 + 0.38 * deep + 0.26 * clay.g + 0.31 * clod.g + 0.19 * grit.b;
	float relief = 1.0 - smoothstep(0.10, 0.96, wear);
	float height = relief * (0.0016 * rim + 0.0013 * ribs - 0.0039 * pressure
			+ 0.00076 * (grit.b - 0.5));
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 across = cross(dy, NORMAL);
	vec3 along = cross(NORMAL, dx);
	float area = dot(dx, across);
	vec3 slope = (across * dFdx(height) + along * dFdy(height)) * sign(area) / max(abs(area), 0.00000001);
	if (wear >= min(1.0, survive) || edge < -0.16 - 0.43 * clod.r - 0.13 * grit.b) {
		discard;
	}
	NORMAL = normalize(NORMAL - 0.77 * slope);
	float mud = 0.154 + 0.086 * clod.r + 0.036 * (grit.b - 0.5);
	float compact = 0.061 + 0.052 * clay.b + 0.038 * grit.r;
	float dark = mix(mud, compact, pressure);
	ALBEDO = vec3(mix(mud, dark + 0.088 * rim + 0.115 * ribs, relief));
	ROUGHNESS = 0.79 - 0.27 * pressure * relief + 0.06 * (grit.g - 0.5);
	SPECULAR = 0.24;
	AO = 1.0 - 0.15 * pressure * relief;
}
