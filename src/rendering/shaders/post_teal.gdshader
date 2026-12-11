// Pass for stencil 2 (interactive objects, hiding spots, documents):
// muted blue-green (G and B kept with lowered saturation), never neon.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
stencil_mode read, compare_equal, 2;

#include "res://src/rendering/shaders/film_common.gdshaderinc"

uniform float saturation : hint_range(0.0, 1.0) = 0.4;
// Minimal blue-green tint so that grey-textured props still read as interactive.
uniform vec3 tint_floor = vec3(0.72, 1.0, 0.95);
uniform float tint_floor_amount : hint_range(0.0, 1.0) = 0.6;
// Interactive objects are lifted a little so they read in the dark.
uniform float lift : hint_range(0.0, 0.4) = 0.12;
// «Сильнее выделять предметы» (Настройки -> Удобство): the tint moves from cyan
// towards grey-blue and a little lighter, for those who do not tell red from
// green (they keep the blue-yellow axis). Still the blue-green category
// (CLAUDE.md, section 2). g_strong_items: 0 - as above, 1 - these.
global uniform float g_strong_items;
uniform vec3 tint_floor_strong = vec3(0.74, 0.92, 1.08);
uniform float tint_floor_amount_strong : hint_range(0.0, 1.0) = 0.65;
uniform float lift_strong : hint_range(0.0, 0.4) = 0.18;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec3 src = screen_color(SCREEN_UV);
	float k = clamp(g_strong_items, 0.0, 1.0);
	float lift_k = mix(lift, lift_strong, k);
	float l = graded_luma(src) * (1.0 - lift_k) + lift_k;
	vec3 gb = vec3(min(src.r, l) * 0.8, max(src.g, l), max(src.b, l));
	float dull = clamp(g_panic, 0.0, 1.0) * (1.0 - 0.65 * k);
	float sat_k = max(saturation * (1.0 - 0.45 * dull), saturation * 0.55);
	vec3 c = mix(vec3(l), gb, sat_k);
	c = mix(c, l * mix(tint_floor, tint_floor_strong, k), mix(tint_floor_amount, tint_floor_amount_strong, k));
	ALBEDO = film_finish(c, SCREEN_UV, FRAGCOORD.xy, TIME);
}
