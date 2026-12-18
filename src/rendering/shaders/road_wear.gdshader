shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D field : filter_linear_mipmap, repeat_enable;
uniform vec2 road_uv = vec2(0.33);
uniform float brightness = 1.0;
uniform float strength = 0.0;
uniform float dry_roughness = 1.0;
uniform vec2 seed_uv;
uniform float road_x;
uniform float half_width = 2.0;
uniform float cross_z;
uniform float cross_width = 0.0;
uniform vec2 footpath = vec2(0.0);

varying vec3 world_p;
varying vec3 world_n;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Input in noise cells. Large and small features use unrelated orientations.
vec3 grain(vec2 q) {
	return texture(field, seed_uv + q * (1.0 / 128.0)).rgb;
}

// One axle, two wheel paths. The slow wander is correlated across the axle.
// Clods and puddles sample the terrain independently under each wheel.
// Returns compacted mud, raised lip, slope and a wider drainage basin.
vec4 ruts(vec2 p, float extent, vec3 clods, float grit, float aa) {
	vec3 bend = grain(p.y * vec2(0.159, 0.083) + vec2(35.0, 9.0));
	float side = p.x - (bend.r - 0.5) * 0.43 - (clods.b - 0.5) * 0.14;
	float gauge = min(0.735, extent * 0.435) + (bend.g - 0.5) * 0.11;
	float offset = abs(side) - gauge;
	float width = 0.063 + 0.122 * clods.r;
	float d = abs(offset) + 0.112 * (clods.g - 0.5) + 0.054 * (grit - 0.5);
	float rut = 1.0 - smoothstep(width * 0.36 - aa, width + aa, d);
	float lip = 1.0 - smoothstep(0.008, 0.078 + aa, abs(d - width - 0.028));
	float basin = 1.0 - smoothstep(0.054, 0.29 + clods.b * 0.34, d);
	float wear = 0.26 + 0.74 * smoothstep(0.19, 0.76, clods.b + bend.b * 0.26);
	float slope = -sign(side * offset) * (4.0 * rut * (1.0 - rut) - lip * 0.38);
	return vec4(rut * wear, lip * wear, slope * wear, basin);
}

void fragment() {
	vec2 p = world_p.xz;
	vec2 uv = p * road_uv;
	float base = dot(texture(dirt, uv).rgb, vec3(0.299, 0.587, 0.114)) * brightness;
	vec2 relief_xy = (texture(relief, uv).rg * 2.0 - 1.0) * strength;
	vec2 surface = texture(orm, uv).rg;
	vec2 pixel = fwidth(p);
	float span = max(pixel.x, pixel.y);
	float detail = 1.0 - smoothstep(0.018, 0.14, span);
	float face = smoothstep(0.92, 0.99, world_n.y);
	vec3 pools = grain(p * vec2(0.76, 0.36));
	vec3 clods = grain(vec2(3.2*p.x - 0.65*p.y, 0.8*p.x + 1.52*p.y));
	vec3 grit = grain(p * 14.7);
	// Oblique, warped depressions cut across the grain of the wheel tracks.
	// The large wet patches bias their extent without filling a whole rut.
	vec2 wash_uv = vec2(1.69*p.x + 0.7*p.y, 1.41*p.y - 0.52*p.x);
	vec3 wash = grain(wash_uv + 0.73*clods.gb + vec2(7.5, 28.0));
	float aa = clamp(0.62 * pixel.x + 0.08 * pixel.y, 0.0015, 0.093);
	vec4 pair = ruts(vec2(p.x - road_x, p.y), half_width, clods, grit.r, aa);
	vec2 tilt = vec2(pair.z, 0.0);
	float border = half_width - abs(p.x - road_x);
	if (cross_width > 0.0) {
		float across = p.y - cross_z;
		vec4 other = ruts(vec2(across, p.x), cross_width, clods.gbr, grit.g,
				clamp(0.62 * pixel.y + 0.08 * pixel.x, 0.0015, 0.093));
		tilt.y = other.z;
		pair = max(pair, other);
		border = max(border, cross_width - abs(across));
	}
	float compaction = 0.46 + 0.54*smoothstep(0.23, 0.72, wash.b);
	float rut = pair.x * compaction;
	float ridge = pair.y * compaction;
	// Expose the actual ground under the two-centimetre slab. The clipping
	// mask belongs to the union of both roads, including at the crossroads.
	float bank = max(0.024, 0.04 + 0.21*clods.b + 0.139*(grit.b-0.5) + 0.172*(pools.g-0.5));
	float verge = 1.0 - smoothstep(0.0, 0.48, border - bank + 0.16*(wash.b - 0.5));
	// Pools grow from hollows and break apart at their ragged, darker meniscus.
	float level = 0.44*wash.r + 0.28*clods.r + 0.16*pools.r + 0.12*grit.b
			+ 0.21*pair.w + 0.018*rut - 0.024*ridge - 0.14*verge;
	float moist = smoothstep(0.44, 0.766, level);
	float edge = 0.019 + min(0.07, 0.36*span);
	float water = smoothstep(0.776 - edge, 0.776 + edge, level);
	float path = smoothstep(0.0, 3.2, footpath.y - abs(p.y - footpath.x));
	float stride = p.x - road_x - 0.36 * (pools.g - 0.5) - 0.13 * (clods.b - 0.5);
	float walked = path * (1.0 - smoothstep(0.14, 0.73, abs(stride) + 0.22 * (grit.g - 0.5)));
	rut *= 1.0 - path * 0.82;
	ridge *= 1.0 - path * 0.73;
	tilt *= 1.0 - path * 0.73;
	water *= 1.0 - path * 0.81;
	float silt = 1.0 - smoothstep(0.002, 0.038 + edge, abs(level - 0.735));
	float mud = base * (1.02 - 0.255*rut + 0.18*ridge - 0.14*moist - 0.14*silt
				- 0.30*verge + 0.17*(pools.g - 0.5) + 0.24*(grit.g - 0.5)
				+ pair.w * (0.25*(wash.g - 0.5) + 0.21*(grit.r - 0.5)));

	// Sparse rounded grit with an irregular centre in each potential cell.
	// Individual stones disappear before their outlines become subpixel.
	vec2 cell = p * 8.3;
	vec2 texel = floor(cell) + floor(seed_uv * 128.0) + 0.5;
	vec3 scatter = textureLod(field, texel / 128.0, 0.0).rgb;
	vec2 local = (fract(cell) - 0.21 - scatter.rg * 0.58) * vec2(0.88, 1.14);
	float dist = length(local);
	float size = 0.085 + 0.09*scatter.r;
	float stone = (1.0 - smoothstep(size*0.52, size, dist))
			* smoothstep(0.69, 0.83, scatter.b) * (1.0 - smoothstep(0.006, 0.036, span));
	mud = mix(mud, base * (0.85 + 0.84 * scatter.g), stone);
	mud *= 1.0 - path * 0.21 + walked * (0.25 + 0.19 * wash.r);

	// Diffuse sky return at grazing angles, plus real direct-light specular.
	// No emission or screen lookup. Shadow, moon and fog stay in control.
	float grazing = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float shine = smoothstep(0.32, 0.78, 0.68*wash.g + 0.32*clods.g + 0.12*(grit.g-0.5));
	float silver = 0.155 + grazing * (0.195 + 0.185*shine) + 0.073*(pools.g-0.5);
	if (border < bank || face < 0.5) {
		discard;
	}
	float coat = face * water;
	ALBEDO = vec3(mix(mix(base, mud, face), silver, coat));
	AO = mix(surface.r, 1.0, coat);
	ROUGHNESS = mix(clamp(surface.g * dry_roughness - face*(0.19*moist + 0.08*rut), 0.36, 1.0),
			0.27 + 0.09*(1.0-detail), coat);
	SPECULAR = mix(0.43, 0.38, coat);
	vec2 bumps = relief_xy * vec2(1.0, -1.0) * (1.0 + 0.55*verge)
			+ detail * tilt * compaction * 0.184 + stone * local * 2.55;
	bumps = mix(bumps, (grit.gb - 0.5)*0.027, water);
	NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX) * vec3(bumps.x, 0.0, bumps.y)) * face);
}
