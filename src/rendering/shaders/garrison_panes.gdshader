shader_type spatial;

// One packed response per opening. The leaves rotate about the hinge
// barrels. Glass moves independently inside the putty; the loop hangs
// from the centre stile of the left leaf.
instance uniform vec4 motion = vec4(0.0);
// Width of visible interior, head offset in metres, direction of travel.
instance uniform vec4 watch = vec4(0.0);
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
		// The dark heavy curtains on the south wall cut most of the
		// sky reflection. The east side still reflects the full treeline.
		if (abs(watch.w) > 0.5) {
			EMISSION *= 0.19;
			ALBEDO *= 0.53;
		}
		if (watch.x > 0.0) {
			// Cast the shadow across the entire opening, including the
			// fanlight. Its mullions and dirty reflections remain in front.
			vec2 q = rest.xy;
			q.x *= watch.w;
			float fold = sin(45.0*q.x + 0.8*sin(9.0*q.x+0.9*q.y));
			float edge_x = mix(-0.52,0.54,watch.x) + 0.008*fold;
			float blind = 1.0 - smoothstep(edge_x-0.032,edge_x+0.025,q.x);
			vec2 h = (rest.xy-watch.yz)*vec2(-watch.w,1.0);
			h.x += h.y*0.14;
			float skull = (length(h/vec2(0.115,0.151))-1.0)*0.115;
			float chin = (length((h-vec2(0.046,-0.088))/vec2(0.072,0.077))-1.0)*0.072;
			float nose = length(h-vec2(0.104,-0.049))-0.023;
			float neck = length((h-vec2(-0.023,-0.168))*vec2(1.0,0.52))-0.092;
			float coat = length((h-vec2(-0.076,-0.517))*vec2(1.0,0.65))-0.239;
			float cap = length((h-vec2(-0.009,0.10))*vec2(0.59,1.0))-0.082;
			float rim = length((h-vec2(0.023,0.057))*vec2(0.123,1.0))-0.021;
			float profile = min(min(skull,chin),min(min(neck,coat),min(nose,min(cap,rim))));
			float shadow = smoothstep(-0.019,0.022,profile);
			float lamp = (0.157+0.016*fold)*(0.91-0.51*length(q-vec2(-0.08,-0.12)));
			EMISSION += vec3(blind*lamp*(0.068+0.932*shadow)*(1.0-0.68*dust));
		}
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
