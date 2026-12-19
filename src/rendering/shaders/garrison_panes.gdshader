shader_type spatial;

// One packed response per opening. The leaves rotate about the hinge
// barrels. Glass moves independently inside the putty; the loop hangs
// from the centre stile of the left leaf.
instance uniform vec4 motion = vec4(0.0);
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 rest;

mat2 turn(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

void vertex() {
	rest = VERTEX;
	if (UV.y > 2.5) {
		vec2 pin = vec2(-0.036, 0.126);
		mat2 lift = turn(-motion.w);
		VERTEX.yz = pin + lift * (VERTEX.yz - pin);
		NORMAL.yz = lift * NORMAL.yz;
	} else if (UV.y > 1.5) {
		// The two panes in each leaf bear on opposite edges.
		float rattle = motion.z * sign(VERTEX.x) * (rest.y < -0.221 ? -1.0 : 1.0);
		VERTEX.z += rattle * (UV2.y - 0.12);
		NORMAL.yz = turn(rattle * 2.8) * NORMAL.yz;
	}
	if (abs(UV.x) > 0.5) {
		vec2 hinge = vec2(0.434 * UV.x, 0.114);
		mat2 swing = turn(UV.x < 0.0 ? motion.x : -motion.y);
		VERTEX.xz = hinge + swing * (VERTEX.xz - hinge);
		NORMAL.xz = swing * NORMAL.xz;
	}
}

void fragment() {
	vec2 p = rest.xy + MODEL_MATRIX[3].zy * 0.173;
	vec3 wear = texture(grain, p * vec2(1.76, 0.21)).rgb;
	float marks = texture(grain, p * 0.39).g;
	if (UV.y > 1.5 && UV.y < 2.5) {
		// Dark blackout cloth behind old, uneven glass. The sky and a
		// distant broken treeline shift with the view and the pane normal.
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normalize(NORMAL));
		vec2 ripple = texture(grain, p * vec2(0.11, 0.053)).rg - 0.5;
		ray.yz += ripple * 0.024;
		vec3 crowns = texture(grain, vec2(ray.z, ray.y * 0.58)).rgb;
		float horizon = 0.035 + 0.137 * crowns.r + 0.056 * crowns.g;
		float sky = smoothstep(horizon - 0.026, horizon + 0.033, ray.y);
		float sheen = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		vec2 edge = min(UV2, 1.0 - UV2);
		float grime = 1.0 - smoothstep(0.01, 0.105, min(edge.x, edge.y));
		float dust = clamp(grime * marks + 0.21 * wear.b, 0.0, 1.0);
		ALBEDO = vec3(0.012 + dust * 0.067);
		EMISSION = vec3((0.009 + sky * 0.088 + 0.043 * sheen) * (1.0 - 0.79 * dust));
		ROUGHNESS = 0.27 + dust * 0.48;
		SPECULAR = 0.19;
	} else {
		float metal = step(0.5, UV.y);
		float worn = smoothstep(0.55, 0.81, wear.r * 0.6 + marks * 0.4);
		ALBEDO = vec3(COLOR.r * (0.83 + wear.g * 0.31 - 0.44 * worn));
		METALLIC = 0.57 * metal;
		ROUGHNESS = 0.85 - 0.46 * metal + worn * 0.12;
	}
}
