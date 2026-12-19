shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://src/rendering/shaders/film_common.gdshaderinc"

uniform sampler2D floor_depth : hint_depth_texture, filter_nearest;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform float time;
varying vec4 cloud;
varying float height;
varying float eye_depth;

void vertex() {
	// Round billows face the eye. Use a world-height fade at the soil
	// instead of chopping a hard semicircle out of each puff.
	vec3 world = MODEL_MATRIX[3].xyz;
	float r = length(MODEL_MATRIX[0].xyz);
	vec3 offset = mat3(INV_VIEW_MATRIX) * vec3(VERTEX.xy * r, 0.0);
	height = world.y + offset.y;
	eye_depth = -(VIEW_MATRIX * vec4(world, 1.0)).z;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world + offset, 1.0);
	cloud = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 drift = cloud.zw + UV * 0.21 + time * vec2(0.055, 0.024);
	float curl = texture(field, drift).r;
	float fine = texture(field, drift * 2.94 - time * 0.095).g;
	float grain = texture(field, drift * 7.8).b;
	float body = 1.0 - smoothstep(0.04, 0.96, length(p) + 0.61 * (curl - 0.5));
	float density = smoothstep(0.06, 0.83, 0.51 * curl + 0.36 * fine + 0.22 * grain);
	float depth = textureLod(floor_depth, SCREEN_UV, 0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		depth = depth * 2.0 - 1.0;
	#endif
	vec4 point = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float fade = smoothstep(0.0, 0.09, -point.z / max(point.w, 0.00001) - eye_depth);
	float light = (0.29 + 0.61 * cloud.y) * (0.78 + 0.35 * fine);
	ALBEDO = film_finish(mono_grade(light), SCREEN_UV, FRAGCOORD.xy, TIME);
	ALPHA = cloud.x * density * body * fade * smoothstep(0.0, 0.045, height) * 0.64;
}
