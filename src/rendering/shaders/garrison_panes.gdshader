shader_type spatial;

// One packed response per opening. The leaves rotate about the hinge
// barrels. Glass moves independently inside the putty; the loop hangs
// from the centre stile of the left leaf.
instance uniform vec4 motion = vec4(0.0);
// Width of visible interior, head offset in metres, direction of travel.
instance uniform vec4 watch = vec4(0.0);
// Rain rate, retained water, local time in seconds and opening index.
instance uniform vec4 rain_glass = vec4(0.0);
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

vec3 water_seed(vec2 cell) {
	vec3 a = fract(cell.xyx * vec3(0.1471, 0.2933, 0.1937));
	a += dot(a, a.yzx + 31.32);
	return fract((a.xxy + a.yzz) * a.zyx);
}

// Coordinates within a convex drop and the fraction covering this pixel.
// Pinned drops stay in place as the glass dries, retreating to smaller beads.
vec3 pinned(vec2 p, float scale, float film, float pixel) {
	vec2 grid = p * scale;
	vec3 seed = water_seed(floor(grid));
	float radius = (0.044 + 0.121 * seed.z * seed.z) * (0.45 + 0.55 * film);
	vec2 delta = fract(grid) - 0.5 - (seed.xy - 0.5) * 0.60;
	delta.y *= 1.0 - 0.16 * seed.z;
	float aa = max(pixel * scale, 0.001);
	float cover = 1.0 - smoothstep(radius - aa, radius + aa, length(delta));
	cover *= min(1.0, radius / aa) * smoothstep(0.0, 0.32, film);
	return vec3(delta / radius, cover);
}

// A moving drop gathers water as it runs down its own pane. Let the
// narrow wake break up into small beads rather than drawing a solid line.
vec3 rivulet(vec2 p, float top, float pane, float pixel) {
	float lane = p.x * 17.0;
	vec3 seed = water_seed(vec2(floor(lane), pane));
	float phase = fract(seed.x + rain_glass.z * (0.16 + 0.19 * seed.y));
	float path = phase * (0.55 + 0.45 * phase);
	float above = 0.69 * path - 0.022 - top;
	float wave = top * 58.0 + 29.0 * seed.y;
	float drift = 0.0025 * sin(wave) + 0.0012 * sin(2.67 * wave);
	float x = (fract(lane) - 0.5 - (seed.z - 0.5) * 0.52) / 17.0 - drift;
	float neck = smoothstep(0.0, 0.012, above);
	float fade = 1.0 - smoothstep(0.035, 0.13 + 0.09 * seed.y, above);
	float width = mix(0.0033 + 0.0016 * seed.x, 0.0013 + 0.00072 * sin(wave * 7.3), neck);
	vec2 q = vec2(x, min(above, 0.0) * 0.78);
	float cover = 1.0 - smoothstep(width - pixel, width + pixel, length(q));
	cover *= min(1.0, width / pixel) * fade * (1.0 - 0.34 * neck);
	cover *= smoothstep(seed.z * 0.76, seed.z * 0.76 + 0.24, rain_glass.x);
	// The rounded shoulder of the head catches the sky. The filament
	// behind it flattens out and loses the glint.
	vec2 slope = q / width;
	slope.y += 0.58 * smoothstep(0.0, 0.003, above) * (1.0 - neck);
	return vec3(slope, cover);
}

void fragment() {
	vec2 p = rest.xy + MODEL_MATRIX[3].zy * 0.173;
	vec3 wear = texture(grain, p * vec2(1.76, 0.21)).rgb;
	float marks = texture(grain, p * 0.39).g;
	if (UV.y > 1.5 && UV.y < 2.5) {
		// Only actual glass triangles receive water. Work in rest space
		// so the beads travel with a shaking leaf, even in a close shot.
		float film = min(1.0, rain_glass.y + 0.21 * rain_glass.x);
		vec3 drop = vec3(0.0);
		float pixel = max(0.00002, 0.56 * length(fwidth(rest.xy)));
		if (film > 0.0 && pixel < 0.009) {
			vec2 local = rest.xy + vec2(0.359, 0.197) * (rain_glass.w + 1.0);
			drop = pinned(local, 34.0, film, pixel);
			vec3 fine = pinned(local.yx + vec2(0.51, 0.27), 73.0, film, pixel).yxz;
			if (fine.z > drop.z) { drop = fine; }
			float pane = step(0.0, rest.x) + 2.0 * (step(-0.221, rest.y) + step(0.2, rest.y));
			float height = mix(0.358, 0.386, step(0.2, rest.y));
			vec3 runlet = rivulet(local, (1.0 - UV2.y) * height, pane + 6.0 * rain_glass.w, pixel);
			if (runlet.z > drop.z) { drop = runlet; }
			drop.z *= 1.0 - smoothstep(0.003, 0.009, pixel);
		}
		vec2 bend = clamp(drop.xy, vec2(-1.0), vec2(1.0)) * drop.z;
		// Dark blackout cloth behind old, uneven glass. The sky and a
		// distant broken treeline shift with the view and the pane normal.
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normalize(NORMAL));
		vec2 ripple = texture(grain, p * vec2(0.11, 0.053)).rg - 0.5;
		ray.yz += ripple * 0.024;
		ray += mat3(MODEL_MATRIX) * vec3(bend * 0.63, 0.0);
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
			vec2 refracted = rest.xy - 0.005 * bend;
			vec2 q = refracted;
			q.x *= watch.w;
			float fold = sin(45.0*q.x + 0.8*sin(9.0*q.x+0.9*q.y));
			float edge_x = mix(-0.52,0.54,watch.x) + 0.008*fold;
			float blind = 1.0 - smoothstep(edge_x-0.032,edge_x+0.025,q.x);
			vec2 h = (refracted-watch.yz)*vec2(-watch.w,1.0);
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
		// A bright sky glint, a dark shoulder and a thin lower caustic.
		vec2 offset = drop.xy - vec2(-0.23 + 0.16 * ray.z, 0.43);
		float glint = 1.0 - smoothstep(0.015, 0.18, dot(offset, offset));
		float rim = smoothstep(0.52, 0.90, length(drop.xy)) * clamp(-drop.y, 0.0, 1.0);
		EMISSION *= 1.0 - 0.43 * drop.z;
		EMISSION += vec3(drop.z * (0.023 + 0.39 * glint + 0.17 * rim));
		ROUGHNESS = mix(0.27 + dust * 0.48, 0.14, 0.22 * film + 0.78 * drop.z);
		SPECULAR = 0.19 + 0.25 * drop.z;
	} else {
		float metal = step(0.5, UV.y);
		float worn = smoothstep(0.55, 0.81, wear.r * 0.6 + marks * 0.4);
		ALBEDO = vec3(COLOR.r * (0.83 + wear.g * 0.31 - 0.44 * worn));
		METALLIC = 0.57 * metal;
		ROUGHNESS = 0.85 - 0.46 * metal + worn * 0.12;
	}
}
