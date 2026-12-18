shader_type spatial;
render_mode cull_disabled, specular_disabled;

// The same soot and aggregate cross corners, brick faces and iron trim.
// The little packet of noise is shared with the road and ash beneath them.
uniform sampler2D field : filter_linear_mipmap, repeat_enable;
varying vec3 site;
varying vec3 outward;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	outward = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 grains(vec2 p) {
	return texture(field, p / 128.0).rgb;
}

void fragment() {
	// Oblique coordinates on small fragments. Flat walls get real vertical courses.
	vec2 p = vec2(site.x + 0.63 * site.z, site.y + 0.29 * site.z - 0.15 * site.x);
	if (UV.x > 0.5) {
		p = vec2(abs(outward.x) > abs(outward.z) ? site.z : site.x, site.y);
	}
	vec3 soot = grains(site.y * vec2(0.0, 0.92) + site.xz * vec2(2.4, 1.4) + site.z * vec2(1.7, 0.0));
	vec3 chips = grains(p * 14.0 + vec2(35.0, 13.0));
	vec3 sand = grains(p * 67.0 + site.zx * 9.0);
	float tone = COLOR.r;
	float face = tone;
	if (UV.x > 0.5) {
		// Unequal limewash coverage, staggered headers and a recessed mortar bed.
		bool shaft = UV.x < 1.5;
		vec2 size = vec2(0.237, 0.091);
		vec2 at = (p + 0.004 * (chips.rg - 0.5) + 0.003 * (sand.gb - 0.5)) / size;
		at.x += 0.5 * mod(floor(at.y), 2.0);
		vec2 dist = (0.5 - abs(fract(at) - 0.5)) * size;
		float aa = clamp(0.44 * length(fwidth(p)), 0.0007, 0.042);
		float edge = min(dist.x, dist.y);
		float joint = smoothstep(0.004 - aa, 0.007 + aa, edge);
		vec2 cell = floor(at) + vec2(0.5, 0.5) + floor(UV.y * 27.0);
		vec3 baked = textureLod(field, cell / 128.0, 0.0).rgb;
		float clay = mix(0.052 + 0.072 * chips.r, 0.082 + 0.101 * baked.r, joint);
		float lift = smoothstep(0.26, 0.47, 0.49 * soot.b + 0.24 * chips.g + 0.18 * sand.g);
		float lime = smoothstep(tone, tone + 0.064, 0.51 * soot.g + 0.26 * chips.r
				+ 0.12 * sand.b + 0.11 * baked.b);
		face = mix(clay, 0.29 + 0.13 * chips.g + 0.091 * soot.b, lime);
		// Carbon accumulates around the roof break and below the rim.
		float heat = 0.0;
		if (shaft) {
			float roof = 2.77 + UV.y * 0.74 + 0.29 * (soot.r - 0.5);
			heat = 0.67 * (1.0 - smoothstep(0.14, 0.59, abs(site.y - roof)));
			heat += smoothstep(3.82, 4.54, site.y + (chips.g - 0.5) * 0.18) * 0.66;
		} else {
			heat = 0.62 * (1.0 - smoothstep(0.09, 0.48, site.y + 0.17 * soot.b));
			heat += UV.y * smoothstep(0.68, 1.06, site.y + 0.29 * (chips.r - 0.5));
		}
		face *= (0.52 + 0.48 * lift) * (1.0 - min(0.89, heat));
		// A worn surface catches light unevenly. Far-away joints merge into tone.
		float detail = 1.0 - smoothstep(0.003, 0.018, aa);
		vec2 bump = (chips.gb - 0.5) * 0.18 + (sand.rg - 0.5) * 0.22;
		vec2 lip = sign(0.5 - fract(at)) * (1.0 - smoothstep(vec2(0.003), vec2(0.011), dist));
		bump -= lip * 0.43 * (1.0 - lime);
		vec3 tangent = abs(outward.x) > abs(outward.z) ? vec3(0,0,1) : vec3(1,0,0);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (bump.x * tangent + vec3(0,bump.y,0)) * detail);
	}
	ALBEDO = vec3(face * (0.59 + 0.41 * chips.b + 0.41 * sand.r));
	ROUGHNESS = 0.98;
}
