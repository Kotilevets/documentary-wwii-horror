shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, ambient_light_disabled, specular_disabled, fog_disabled;

// The haze receives real spotlight shadowing. Neither moonlight nor a
// patrolman's torch can light up this layer outside the tower's sweep.
uniform vec3 lamp;
uniform sampler2D mist_map : repeat_enable, filter_linear_mipmap;
uniform float elapsed = 0.0;
varying vec3 world;
varying vec3 to_lamp;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	to_lamp = mat3(VIEW_MATRIX) * (lamp - world);
}

void fragment() {
	vec2 drift = world.xz + vec2(-0.26, 0.06) * elapsed;
	vec2 eddy = texture(mist_map, drift * 0.012).rg - 0.5;
	vec2 curl = drift + eddy * 1.78 + UV.x * vec2(0.66, 0.4);
	float fog = texture(mist_map, curl * vec2(0.011, 0.044)).b;
	float grain = texture(mist_map, curl * 0.086 - 0.008 * elapsed).r;
	float cloud = smoothstep(0.26, 0.81, fog * 0.77 + grain * 0.23);
	ALBEDO = vec3(1.0);
	ALPHA = (0.023 + 0.10 * cloud) * (1.0 - smoothstep(0.01, 1.87, UV.x));
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL && dot(LIGHT, normalize(to_lamp)) > 0.99999) {
		DIFFUSE_LIGHT += vec3(0.33) * ATTENUATION;
	}
}
