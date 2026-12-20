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
// Pausable field clock, falling rain, water retained after the shower.
uniform vec3 shower = vec3(0.0);
#include "res://src/rendering/shaders/boot_rings.gdshaderinc"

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

// A short packet of capillary waves in a shallow pool. The centre stays
// fixed until the packet has died out. Even at full radius the rim fades
// inside its cell, so no search of neighbouring cells is needed.
vec3 ripple(vec2 grid) {
	vec2 tile = floor(grid) + floor(seed_uv * 128.0) + 0.5;
	vec3 key = textureLod(field, tile / 128.0, 0.0).rgb;
	float cycle = shower.x * (0.67 + 0.43 * key.r) + key.b;
	vec3 spot = textureLod(field, (tile + vec2(19.0, 37.0) * floor(cycle)) / 128.0, 0.0).rgb;
	float age = fract(cycle);
	vec2 delta = fract(grid) - (0.34 + 0.32 * spot.rg);
	float radius = length(delta);
	float front = age * (0.39 + 0.09 * key.g);
	float behind = front - radius;
	float amp = smoothstep(0.0, 0.058, age) * (1.0 - smoothstep(0.19, 0.66, age))
			* smoothstep(-0.032, 0.018, behind) * (1.0 - smoothstep(0.01, 0.19, behind))
			* (1.0 - smoothstep(0.27, 0.337, radius));
	amp *= smoothstep(spot.b * 0.86, spot.b * 0.86 + 0.14, shower.y);
	float crest = amp * sin(60.0 * behind);
	return vec3(delta * (crest / max(radius, 0.018)), crest);
}

// A soft silhouette clipped against the gabled envelope. These three
// village roofs stay in the water even when the camera pitches down.
float roof_in_pool(vec2 p, vec3 ray, vec4 roof, vec2 height) {
	vec2 rel = p - roof.xy;
	vec2 inv = 1.0 / (ray.xz + mix(vec2(-0.0001), vec2(0.0001), step(vec2(0.0), ray.xz)));
	vec2 u = (-rel - roof.zw) * inv;
	vec2 v = (-rel + roof.zw) * inv;
	vec2 a = min(u, v);
	vec2 b = max(u, v);
	float start = max(max(a.x, a.y), 0.0);
	float end_t = min(b.x, b.y);
	if (end_t <= start) {
		return 0.0;
	}
	float ridge = clamp(-rel.x * inv.x, start, end_t);
	float h1 = height.x + height.y * (1.0 - abs(rel.x + ray.x * start) / roof.z);
	float h2 = height.x + height.y * (1.0 - abs(rel.x + ray.x * ridge) / roof.z);
	float skyline = max(h1 - ray.y * start, h2 - ray.y * ridge);
	return smoothstep(-0.15, 0.16, skyline) * smoothstep(0.0, 0.28, end_t - start)
			* (1.0 - smoothstep(7.5, 23.0, start));
}

float reflected_bank(vec2 p, vec3 ray) {
	float shape = max(roof_in_pool(p, ray, vec4(0.0, 6.0, 3.4, 2.7), vec2(2.8, 1.7)),
			roof_in_pool(p, ray, vec4(12.0, -4.0, 3.31, 2.81), vec2(3.49, 1.28)));
	shape = max(shape, roof_in_pool(p, ray, vec4(-9.0, 8.0, 2.9, 2.45), vec2(2.8, 1.5)));
	if (ray.z < -0.035 && p.y > -31.0) {
		float path = (-31.0 - p.y) / ray.z;
		float x = p.x + ray.x * path;
		float y = ray.y * path;
		// Near trunks and a broken band of distant branches in the haze.
		float trunk = min(min(abs(x - 9.0), abs(x - 2.5)), min(abs(x + 3.0), abs(x - 15.0)));
		vec3 twigs = textureLod(field, vec2(x * 0.061, y * 0.022) + seed_uv, 0.6).rgb;
		float shade = 0.75 * (1.0 - smoothstep(0.16, 0.45, trunk));
		shade += smoothstep(0.25, 0.86, twigs.r) * smoothstep(1.0, 7.0, y);
		float crown = 1.0 - smoothstep(9.4, 13.5, y + 2.4 * (twigs.g - 0.5));
		shape = max(shape, min(0.82, shade) * crown * (1.0 - smoothstep(9.0, 35.0, path)));
	}
	return shape;
}

#include "res://src/rendering/shaders/garrison_pools.gdshaderinc"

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
	if (shower.z > 0.0) {
		// Saturated wheel paths fill first. A little dry grit still breaks
		// up the shoulders even when the bottoms of the ruts run together.
		level += shower.z * (0.034 + 0.083 * pair.w + 0.018 * rut) * (1.0 - verge);
	}
	if (garrison && abs(p.x) < 3.0 && p.y > 3.6 && p.y < 12.4) { level = 0.0; }
	if (yard_soil) {
		level = yard_depth(p,clods,grit,pools,wash);
		tilt = vec2(0.0);
		verge = 0.0;
		rut = 0.0;
		ridge = 0.0;
	}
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
	if (!yard_soil && (border < bank || face < 0.5)) {
		discard;
	}
	float coat = face * water;
	vec2 waves = vec2(0.0);
	if (shower.z > 0.0) {
		float outside = garrison ? 1.0-smoothstep(3.28,3.76,p.y) : 1.0;
		mud *= 1.0 - shower.z * (0.09 + 0.10 * moist) * outside;
		if (yard_soil) {
			mud = base * (1.0 - outside * shower.z * (0.21 + 0.23 * moist + 0.12 * silt));
		}
		// Broad sky return, broken up by the dirt and low clouds. The
		// moon itself is the existing directional light on the new normal.
		silver += shower.z * (0.044 + 0.19 * grazing * grazing + 0.064 * (pools.b - 0.5));
		if (shower.y > 0.0 && water > 0.0 && span < 0.029) {
			// Two independently phased, rotated sets of impact points.
			// A 4 cm wavelength disappears as it approaches two pixels.
			mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
			vec3 a = ripple(p * 2.45);
			vec3 b = ripple(turn * p * 2.11 + vec2(46.3, 11.7));
			float fade = (1.0 - smoothstep(0.008, 0.029, span)) * shower.z;
			vec3 drain = yard_soil ? gutter_wave(p) : vec3(0.0);
			vec2 slope = (a.xy + b.xy * turn + drain.xy) * fade;
			silver += drain.z * 0.16 * fade;
			vec2 eye = (mat3(INV_VIEW_MATRIX) * VIEW).xz;
			waves = slope * 0.112;
			silver += 0.22 * dot(eye, slope) + 0.074 * (a.z + b.z) * fade;
		}
		if (water > 0.0 && span < 0.044 && active_rings()) {
			vec3 hit = boot_rings(p) * (1.0 - smoothstep(0.012, 0.044, span));
			waves += hit.xy * 0.34;
			silver += hit.z * 0.18 + 0.31 * dot(hit.xy, (mat3(INV_VIEW_MATRIX) * VIEW).xz);
		}
		if (water > 0.0 && span < 0.21) {
			vec3 dir = mat3(INV_VIEW_MATRIX) * VIEW;
			vec2 choppy = waves + (grit.gb - 0.5) * 0.013 + 0.004 * (clods.rb - 0.5);
			if (garrison) { choppy *= 0.59; }
			vec3 ray = reflect(-dir, normalize(vec3(choppy.x, 1.0, choppy.y)));
			float bank_image = garrison ? 0.0 : reflected_bank(p, ray);
			float clouds = textureLod(field, ray.xz / (0.25 + max(0.0, ray.y)) * 0.127, 0.93).g;
			silver *= (0.89 + 0.25 * clouds) * (1.0 - 0.78 * bank_image * shower.z
					* (1.0 - smoothstep(0.085, 0.21, span)));
			if (garrison) {
				float image = post_image(p,ray,silver);
				// The facade masks the sky, but wave crests still scatter light.
				image += dot(waves,vec2(0.49,-0.36)) + 0.27*length(waves);
				image *= 0.93+0.09*clods.r+0.04*grit.b;
				silver = mix(silver,image,1.0-smoothstep(0.08,0.2,span));
			}
		}
		silver = clamp(silver, 0.052, 0.76);
	}
	ALBEDO = vec3(mix(mix(base, mud, face), silver, coat));
	AO = mix(surface.r, 1.0, coat);
	ROUGHNESS = mix(clamp(surface.g * dry_roughness - face*(0.19*moist + 0.08*rut), 0.36, 1.0),
			0.27 + 0.09*(1.0-detail), coat);
	if (shower.z > 0.0) {
		ROUGHNESS = mix(ROUGHNESS, mix(0.56 - 0.22 * moist, 0.23 + 0.12 * (1.0 - detail), coat),
				shower.z * face);
	}
	SPECULAR = mix(0.43, 0.38, coat);
	vec2 bumps = relief_xy * vec2(1.0, -1.0) * (1.0 + 0.55*verge)
			+ detail * tilt * compaction * 0.184 + stone * local * 2.55;
	bumps = mix(bumps, (grit.gb - 0.5)*0.027 + waves, water);
	NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX) * vec3(bumps.x, 0.0, bumps.y)) * face);
}
