shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D field : filter_linear_mipmap, repeat_enable;

varying vec3 seed;
varying vec2 radial;
varying vec3 world_p;
varying float wall;

void vertex() {
	// Integer and half-integer grid positions must not produce identical trees.
	vec2 c = MODEL_MATRIX[3].xz;
	vec3 key = fract(vec3(c, c.x + c.y) * vec3(0.1371, 0.2713, 0.1937) + vec3(0.122, 0.473, 0.763));
	seed = fract(key * (key.yzx + vec3(10.73, 15.91, 23.71)));
	radial = VERTEX.xz;
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wall = 1.0 - smoothstep(0.05, 0.8, abs(NORMAL.y));
}

vec3 grain(vec2 point) {
	return texture(field, point / 128.0).rgb;
}

void fragment() {
	vec2 xz = world_p.xz;
	float h = world_p.y;
	float radius = max(0.001, length(radial));
	vec2 outwards = radial / radius;
	vec2 around = vec2(-outwards.y, outwards.x);
	float turn = atan(radial.y, radial.x + 0.00001) / TAU;
	float pixel = length(fwidth(world_p));
	float close_up = 1.0 - smoothstep(0.018, 0.108, pixel);

	// Overlapping scales of worn plates, corky growth and scaly lichen.
	vec3 weather = grain(vec2(dot(xz, vec2(2.9,-1.53)), h*1.14 + dot(xz,vec2(1.67,1.43))));
	vec3 growth = grain(vec2(dot(xz,vec2(7.21,6.46)), h*4.7 + dot(xz,vec2(-3.1,3.46)))
			+ weather.gb*1.12);
	vec3 fleck = grain(vec2(dot(xz,vec2(-21.0,34.0)), h*21.0 + dot(xz,vec2(19.0,11.0)))
			+ growth.gb*1.76);
	vec3 split = grain(vec2(dot(xz,vec2(44.0,23.0)) + h*0.52, h*3.8 + dot(xz,vec2(-3.2,6.3)))
			+ growth.rg*1.35 + fleck.gb*0.28);

	// Wound left by a dead branch. Roll the surrounding grain around the
	// scar, raise the collar and shade a small recess under the broken core.
	vec2 cell = vec2(8.0*fract(turn + seed.x), 1.06*h + seed.y*45.0);
	vec2 address = floor(cell) + floor(seed.xy*128.0);
	vec3 knot = textureLod(field, (address + 0.5)/128.0, 0.0).rgb;
	vec2 q = (fract(cell) - 0.34 - 0.32*knot.rg) * vec2(4.05, 8.75);
	q.x += (knot.g - 0.5) * 0.39*q.y;
	float scatter = smoothstep(0.61, 0.77, knot.b);
	float dist = length(q) + 0.19*(growth.g - 0.5) + 0.092*(fleck.r - 0.5);
	float burl = scatter * (1.0 - smoothstep(0.18, 1.23, dist));
	float scar = scatter * (1.0 - smoothstep(0.36, 0.55, dist));
	float rim = scatter * (1.0 - smoothstep(0.03, 0.29, abs(dist - 0.69)));

	vec2 flow = vec2(0.051*(weather.r - 0.5) + 0.017*(growth.b - 0.5),
			0.11*(weather.g - 0.5) + 0.039*(growth.r - 0.5));
	flow *= smoothstep(0.18, 0.75, h);
	flow += vec2(-0.027,0.043)*q*burl;
	float scale_y = 0.32 + 0.12*seed.y;
	vec2 uv = seed.xy + vec2(turn,-h*scale_y) + flow;
	// Explicit angular derivatives keep mip selection continuous across the
	// cylinder's wrap. The angular texture covers exactly one circumference.
	vec2 dx = vec2(dot(dFdx(radial),around)/(TAU*radius), -dFdx(h)*scale_y) + dFdx(flow);
	vec2 dy = vec2(dot(dFdy(radial),around)/(TAU*radius), -dFdy(h)*scale_y) + dFdy(flow);
	float base = textureGrad(plates, uv, dx, dy).r;
	vec2 ridges = textureGrad(relief, uv, dx, dy).rg * 2.0 - 1.0;
	vec2 dry = textureGrad(orm, uv, dx, dy).rg;
	float cleft = 1.0 - smoothstep(0.032, 0.096, base);
	float fissure = (1.0 - smoothstep(0.012, 0.081, abs(split.r - 0.42)))
			* smoothstep(0.2, 0.61, growth.b) * close_up;
	float bloom = 0.50*growth.g + 0.35*weather.b + 0.19*fleck.b
			+ 0.055*dot(outwards,vec2(0.35,-0.84)) - 0.056*seed.z;
	float lichen = smoothstep(0.615, 0.722, bloom) * (1.0 - 0.59*cleft);
	float foot = mix(0.69, 1.0, smoothstep(0.04, 0.72, h + 0.27*(weather.r-0.5)));
	float tone = mix(0.82,1.35,seed.z) * (0.79 + 0.45*weather.g);
	float bark = base * tone * (1.08 - 0.40*cleft - 0.44*fissure + 0.28*(split.g-0.5));
	bark = mix(bark, 0.155 + 0.109*fleck.g, lichen);
	bark = mix(bark, 0.188 + 0.064*(split.g-0.5), 0.78*rim);
	bark = mix(bark, 0.025 + 0.07*fleck.b, scar);
	ALBEDO = vec3(bark * foot);
	AO = dry.r * (1.0 - 0.38*scar - 0.17*cleft);
	ROUGHNESS = clamp(dry.g + 0.11*lichen - 0.08*rim, 0.62, 1.0);
	SPECULAR = 0.24;

	vec2 slope = ridges * 1.46 + (split.gb - 0.5) * 0.19 * close_up;
	slope += vec2(0.48,-0.36) * q * (2.4*rim - 3.2*burl);
	vec2 ring = outwards + around * slope.x;
	vec3 bent = normalize(vec3(ring.x,-slope.y,ring.y));
	NORMAL = normalize(mix(NORMAL, mat3(VIEW_MATRIX)*bent, wall));
}
