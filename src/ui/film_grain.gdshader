// Menu background: black, archive film grain, a soft vignette, a rare
// flicker. Black and white only (CLAUDE.md, 2).
shader_type canvas_item;

// Only enabled by the title screen, never during brightness calibration.
uniform bool show_still = false;
uniform sampler2D title_still : filter_linear, repeat_disable, hint_default_black;

uniform float grain : hint_range(0.0, 0.3) = 0.07;
uniform float base : hint_range(0.0, 0.3) = 0.05;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float t = floor(TIME * 24.0);
	float n = hash(FRAGCOORD.xy * 0.5 + t * 17.0) - 0.5;
	vec2 c = UV - 0.5;
	float vig = 1.0 - smoothstep(0.2, 0.85, length(c * vec2(1.4, 1.0)));
	float flicker = 1.0 + 0.04 * sin(TIME * 9.0) * step(0.97, hash(vec2(t, 3.0)));
	float v = (base * vig + n * grain) * flicker;
	if (show_still) {
		// Fill the window, keeping the clock face round in wider aspect ratios.
		float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x * 9.0 / 16.0;
		vec2 anchor = vec2(0.73, 0.31);
		vec2 pos = (UV - anchor) * min(vec2(aspect, 1.0 / aspect), vec2(1.0)) + anchor;
		vec3 photo = texture(title_still, pos).rgb;
		float y = dot(photo, vec3(0.299, 0.587, 0.114));
		float edge = smoothstep(0.23, 0.72, UV.x) * (1.0 - smoothstep(0.16, 0.74, length(UV - anchor)));
		v += pow(y, 1.6) * edge * 0.93;
	}
	COLOR = vec4(vec3(max(v, 0.0)), 1.0);
}
