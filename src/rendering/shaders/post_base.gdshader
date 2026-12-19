// Pass for the unmarked world (stencil 0): hard B&W or warm sepia.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
stencil_mode read, compare_equal, 0;

#include "res://src/rendering/shaders/film_common.gdshaderinc"
#include "res://src/rendering/shaders/window_shade.gdshaderinc"
#include "res://src/rendering/shaders/unease.gdshaderinc"
#include "res://src/rendering/shaders/tea_mist.gdshaderinc"
#include "res://src/rendering/shaders/hollows.gdshaderinc"
#include "res://src/rendering/shaders/lashes.gdshaderinc"

// The side of the frame loses focus before the place he is looking at.
// Sample only the current screen copy, without painting a silhouette. The
// opposing side softens more strongly than the visible figure. Do not move
// the central sight line, the colour masks, camera or interaction ray.
instance uniform vec4 edge_focus = vec4(0.0);

float peripheral_luma(vec2 uv) {
	vec3 original = screen_color(uv);
	if (edge_focus.z <= 0.0) {
		return graded_luma(original);
	}
	vec2 radius = (uv - vec2(0.5)) * vec2(1.47, 1.0);
	float edge = smoothstep(0.21, 0.60, length(radius));
	float side = edge_focus.w;
	vec2 offset = (uv - edge_focus.xy) * vec2(1.54, 0.8);
	float subject = (1.0 - smoothstep(0.09, 0.32, length(offset))) * side;
	float fear = edge_focus.z * edge;
	float haze = fear * (1.0 - subject) * (0.59 + 0.39 * side);
	vec2 blur = (uv - vec2(0.5)) * (0.016 * haze);
	vec3 silk = to_perceptual(0.5 * (textureLod(screen_tex, uv - blur, 2.3).rgb
			+ textureLod(screen_tex, uv - 0.38 * blur, 1.6).rgb));
	float light = graded_luma(mix(original, silk, haze * 0.91));
	return light * (1.0 - 0.33 * haze);
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float value = peripheral_luma(SCREEN_UV);
	if (pane_light.x >= 0.0 || tea_air.x > 0.0 || hollow_air.z > 0.0) {
		float z = textureLod(pane_depth, SCREEN_UV, 0.0).r;
		vec4 clip = vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
		#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
			clip.z = z * 2.0 - 1.0;
		#endif
		vec4 view = INV_PROJECTION_MATRIX * clip;
		vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz / max(view.w, 0.00001), 1.0)).xyz;
		if (hollow_air.z > 0.0) {
			value = in_hollows(value, INV_VIEW_MATRIX[3].xyz, world);
		}
		if (pane_light.x >= 0.0) {
			value = pane_grade(value, world);
			if (unease > 0.12) {
				value = charred_room(value, world);
			}
		}
		if (tea_air.x > 0.0) {
			value = tea_mist(value, INV_VIEW_MATRIX[3].xyz, world);
		}
	}
	if (unease > 0.06) {
		value = double_image(value, SCREEN_UV);
	}
	if (lashes.y > 0.0) {
		value = wet_lashes(value, SCREEN_UV, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y);
	}
	vec3 c = mono_grade(value);
	ALBEDO = film_finish(c, SCREEN_UV, FRAGCOORD.xy, TIME);
}
