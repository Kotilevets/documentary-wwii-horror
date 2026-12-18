shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 relative;
varying vec3 variation;
varying float radius;

void vertex() {
	// Never move the top of the flare away from the original CSG trunk.
	// Shorten the spread of roots inwards near roads, wire and barracks.
	float r = length(VERTEX.xz);
	float space = INSTANCE_CUSTOM.x;
	float spread = max(r - 0.314, 0.0);
	VERTEX.xz *= 1.0 - spread * (1.0 - space) / max(r, 0.001);
	if (UV2.x > 0.5) {
		// In the few places where an existing tree grows in a wheel
		// track, tuck litter below grade rather than on the traffic lane.
		VERTEX.y -= 0.10 * (1.0 - smoothstep(0.08, 0.26, space));
	}
	vec2 c = MODEL_MATRIX[3].xz;
	vec3 key = fract(vec3(c, c.x + c.y) * vec3(0.1371, 0.2713, 0.1937) + vec3(0.122, 0.473, 0.763));
	variation = fract(key * (key.yzx + vec3(10.73, 15.91, 23.71)));
	relative = mat3(MODEL_MATRIX) * VERTEX;
	radius = INSTANCE_CUSTOM.y;
}

void fragment() {
	// Continue the trunk's radial bark down onto the flared roots.
	float outwards = max(0.0, length(relative.xz) - radius);
	float angle = atan(relative.z, relative.x) / 6.2831853;
	float height = relative.y - outwards * 0.88;
	vec2 bark_uv = variation.xy + vec2(angle, -height * (0.32 + 0.12 * variation.y));
	float fibre = dot(texture(bark, bark_uv).rgb, vec3(0.2126, 0.7152, 0.0722));
	float gain = mix(0.76, 1.33, variation.z);
	float relief = mix(1.0, clamp(fibre / 0.108, 0.26, 2.45) * gain, UV.y);
	ALBEDO = vec3(UV.x * relief);
	ROUGHNESS = 0.96;
	EMISSION = ALBEDO * 0.054;
}
