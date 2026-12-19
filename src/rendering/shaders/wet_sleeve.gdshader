shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float dry_roughness = 0.96;
uniform float dry_specular = 0.5;
uniform float wetness : hint_range(0.0, 1.0);
varying vec3 cloth;
varying flat vec2 offset;

void vertex() {
	// The wrist is at the origin and the elbow along +Z, in metres.
	// Keeping water in sleeve space also works for the mirrored arm.
	cloth = VERTEX;
	offset = determinant(mat3(MODEL_MATRIX)) < 0.0 ? vec2(37.0, 61.0) : vec2(0.0);
}

void fragment() {
	float top = smoothstep(-0.65, 0.95, normalize(cloth.xy).y);
	vec2 fabric = cloth.xz + cloth.y * vec2(0.68, -0.37);
	vec3 stain = texture(wash, fabric * vec2(0.53, 0.36) + offset / 128.0).rgb;
	vec3 nap = texture(wash, fabric * vec2(6.7, 3.5) + offset / 128.0).rgb;
	// The turned cuff and its two rows of thread wick water first.
	float cuff = 1.0 - smoothstep(0.043, 0.074, cloth.z);
	float thread = smoothstep(0.32, 0.48, COLOR.r);
	float front = 0.77 - 0.28 * top - 0.22 * cuff - 0.07 * thread
			+ 0.48 * (stain.r - 0.5) + 0.17 * (nap.g - 0.5);
	float soaked = smoothstep(max(0.0, front - 0.13), max(0.16, front + 0.13), wetness);
	float damp = mix(wetness, soaked, 0.65);
	// The raised button sheds water instead of absorbing it.
	float button = step(0.026, cloth.y) * (1.0 - smoothstep(0.0073, 0.0077,
			length(cloth.xz - vec2(0.0, 0.03))));
	float wool = 1.0 - damp * mix(0.46 - 0.11 * thread + 0.17 * (nap.r - 0.5), 0.09, button);

	// One candidate per 12.8 mm cell, wrapping exactly around the cuff.
	// Stable centers and filtered edges prevent crawling as the arm moves.
	vec2 grid = vec2(16.0 * atan(cloth.x, cloth.y) / TAU, cloth.z / 0.0128);
	vec3 seed = textureLod(wash, (floor(grid) + offset + 0.5) / 128.0, 0.0).rgb;
	vec2 delta = fract(grid) - (0.20 + 0.60 * seed.rg);
	float radius = 0.055 + 0.066 * seed.g;
	float footprint = max(0.012, length(fwidth(cloth)) / 0.0256);
	float bead = 1.0 - smoothstep(radius - footprint, radius + footprint, length(delta));
	bead *= top * damp * smoothstep(0.61, 0.86, seed.b);
	bead *= 1.0 - smoothstep(0.08, 0.21, footprint);
	float glint = smoothstep(-0.4, 0.6, dot(delta, vec2(-0.6, 0.8)) / radius);

	ALBEDO = tint.rgb * (COLOR.rgb * wool * (1.0 - 0.3 * bead) + vec3(bead * 0.31 * glint));
	ROUGHNESS = dry_roughness - 0.16 * damp - 0.43 * bead;
	SPECULAR = dry_specular + 0.14 * bead;
}
